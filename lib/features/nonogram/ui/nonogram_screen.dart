import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/engine/game_controller.dart';
import '../../../core/engine/game_session.dart';
import '../../../core/feedback/feedback_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/game_scaffold.dart';
import '../../../core/widgets/puzzle_loader.dart';
import '../engine/nonogram_engine.dart';
import '../state/nonogram_controller.dart';

class NonogramScreen extends StatelessWidget {
  const NonogramScreen({super.key, required this.session});

  final GameSession session;

  @override
  Widget build(BuildContext context) => PuzzleLoader<NonogramPuzzle>(
    session: session,
    generate: NonogramEngine.generate,
    builder: (context, p) => _NonogramGame(session: session, puzzle: p),
  );
}

class _NonogramGame extends StatefulWidget {
  const _NonogramGame({required this.session, required this.puzzle});

  final GameSession session;
  final NonogramPuzzle puzzle;

  @override
  State<_NonogramGame> createState() => _NonogramGameState();
}

class _NonogramGameState extends State<_NonogramGame>
    with SingleTickerProviderStateMixin {
  late final NonogramController _c = NonogramController(widget.puzzle);
  late final Ticker _ticker = createTicker(_onTick);
  final _repaint = ValueNotifier<int>(0);

  late final List<double> _fill = List.filled(
    widget.puzzle.size * widget.puzzle.size,
    0,
  );
  late final List<double> _cross = List.filled(_fill.length, 0);
  double _win = 0;
  bool _reduced = false;
  Duration _last = Duration.zero;

  /// Dernière case touchée (met en valeur sa ligne et sa colonne).
  int? _focus;

  // Suivi du geste en cours.
  int? _down;
  bool _pending = false;
  bool _stroking = false;
  Timer? _holdTimer;
  int? _lastPainted;

  @override
  void initState() {
    super.initState();
    _c.addListener(_sync);
    // Reprise d'une partie : la grille s'affiche directement dans son état.
    _snap();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
    if (_reduced) {
      _ticker.stop();
      _snap();
      _repaint.value++;
    }
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    _ticker.dispose();
    _c.removeListener(_sync);
    _c.dispose();
    _repaint.dispose();
    super.dispose();
  }

  bool _settled() {
    final won = _c.status == GameStatus.won;
    if ((won ? 1.0 : 0.0) != _win) return false;
    for (var i = 0; i < _fill.length; i++) {
      if (_fill[i] != (_c.marks[i] == NonoMark.filled ? 1.0 : 0.0)) {
        return false;
      }
      if (_cross[i] != (_c.marks[i] == NonoMark.crossed ? 1.0 : 0.0)) {
        return false;
      }
    }
    return true;
  }

  void _sync() {
    if (_reduced) {
      _snap();
      _repaint.value++;
      return;
    }
    if (!_settled() && !_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _snap() {
    for (var i = 0; i < _fill.length; i++) {
      _fill[i] = _c.marks[i] == NonoMark.filled ? 1 : 0;
      _cross[i] = _c.marks[i] == NonoMark.crossed ? 1 : 0;
    }
    _win = _c.status == GameStatus.won ? 1 : 0;
  }

  double _approach(double v, double target, double step) =>
      v < target ? math.min(target, v + step) : math.max(target, v - step);

  void _onTick(Duration elapsed) {
    final dt = math.min((elapsed - _last).inMicroseconds / 1e6, 0.05);
    _last = elapsed;
    final step = dt / 0.18;
    for (var i = 0; i < _fill.length; i++) {
      _fill[i] = _approach(
        _fill[i],
        _c.marks[i] == NonoMark.filled ? 1 : 0,
        step,
      );
      _cross[i] = _approach(
        _cross[i],
        _c.marks[i] == NonoMark.crossed ? 1 : 0,
        step,
      );
    }
    _win = _approach(_win, _c.status == GameStatus.won ? 1 : 0, dt / 2.0);
    _repaint.value++;
    if (_settled()) _ticker.stop();
  }

  // --- gestes -------------------------------------------------------------

  void _down0(int cell) {
    if (_c.isOver) return;
    _down = cell;
    _pending = true;
    _stroking = false;
    _focus = cell;
    _holdTimer?.cancel();
    _holdTimer = Timer(const Duration(milliseconds: 380), () {
      if (!_pending) return;
      _pending = false;
      _stroking = true;
      Haptics.tick();
      _lastPainted = cell;
      _c.beginStroke(_other, cell);
    });
  }

  NonoMark get _other => _c.crossMode ? NonoMark.filled : NonoMark.crossed;

  void _move(int? cell) {
    if (cell == null || _down == null) return;
    if (cell != _focus) {
      _focus = cell;
      _repaint.value++;
    }
    if (_pending && cell != _down) {
      _holdTimer?.cancel();
      _pending = false;
      _stroking = true;
      _lastPainted = _down;
      _c.beginStroke(_c.tapMark, _down!);
    }
    if (_stroking) {
      // Un geste rapide saute des cases : on relie la précédente à celle-ci.
      final n = _c.size;
      final from = _lastPainted ?? cell;
      final dx = cell % n - from % n, dy = cell ~/ n - from ~/ n;
      final steps = math.max(dx.abs(), dy.abs());
      for (var k = 1; k <= steps; k++) {
        final x = from % n + (dx * k / steps).round();
        final y = from ~/ n + (dy * k / steps).round();
        _c.paint(y * n + x);
      }
      if (steps == 0) _c.paint(cell);
      _lastPainted = cell;
    }
  }

  void _up() {
    _holdTimer?.cancel();
    if (_pending && _down != null) {
      _c.beginStroke(_c.tapMark, _down!);
    }
    _c.endStroke();
    _pending = false;
    _stroking = false;
    _lastPainted = null;
    _down = null;
    _focus = null;
    _repaint.value++;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GameScaffold(
      session: widget.session,
      controller: _c,
      help: 'Touche pour remplir · appui long pour une croix · glisse pour en faire plusieurs',
      winDelay: const Duration(milliseconds: 2300),
      actions: () => [
        GameAction(
          icon: Icons.close_rounded,
          label: 'Croix',
          active: _c.crossMode,
          onTap: _c.toggleMode,
        ),
        GameAction(
          icon: Icons.undo_rounded,
          label: 'Annuler',
          onTap: _c.canUndo ? _c.undo : null,
        ),
      ],
      board: LayoutBuilder(
        builder: (context, box) {
          final geo = NonogramGeo(widget.puzzle);
          final w = box.maxWidth.isFinite ? box.maxWidth : 340.0;
          final h = box.maxHeight.isFinite ? box.maxHeight : double.infinity;
          final cs = math.min(w / geo.units, h / geo.unitsH);
          final size = Size(cs * geo.units, cs * geo.unitsH);
          int? cellAt(Offset p) {
            final x = (p.dx / cs - geo.gw).floor();
            final y = (p.dy / cs - geo.gh).floor();
            final n = widget.puzzle.size;
            if (x < 0 || y < 0 || x >= n || y >= n) return null;
            return y * n + x;
          }

          return SizedBox(
            key: const ValueKey('nonogram-board'),
            width: size.width,
            height: size.height,
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (e) {
                final cell = cellAt(e.localPosition);
                if (cell != null) _down0(cell);
              },
              onPointerMove: (e) => _move(cellAt(e.localPosition)),
              onPointerUp: (_) => _up(),
              onPointerCancel: (_) => _up(),
              child: ListenableBuilder(
                listenable: _c,
                builder: (context, _) => CustomPaint(
                  painter: _BoardPainter(
                    repaint: _repaint,
                    geo: geo,
                    c: _c,
                    fill: _fill,
                    cross: _cross,
                    win: () => _win,
                    focus: () => _focus,
                    hinted: _c.hint?.cells.toSet() ?? const {},
                    scheme: scheme,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Géométrie en unités de case : marge d'indices à gauche et en haut.
class NonogramGeo {
  NonogramGeo(this.puzzle) {
    double clueW(int v) => v >= 10 ? 0.86 : 0.52;
    var gw = 0.0, gh = 0.0;
    for (final row in puzzle.rowClues) {
      gw = math.max(gw, row.fold(0.0, (a, v) => a + clueW(v)));
    }
    for (final col in puzzle.colClues) {
      gh = math.max(gh, col.length * 0.56);
    }
    this.gw = gw + 0.25;
    this.gh = gh + 0.2;
  }

  final NonogramPuzzle puzzle;
  late final double gw;
  late final double gh;

  double get units => gw + puzzle.size;
  double get unitsH => gh + puzzle.size;
}

class _BoardPainter extends CustomPainter {
  _BoardPainter({
    required Listenable repaint,
    required this.geo,
    required this.c,
    required this.fill,
    required this.cross,
    required this.win,
    required this.focus,
    required this.hinted,
    required this.scheme,
  }) : super(repaint: repaint);

  final NonogramGeo geo;
  final NonogramController c;
  final List<double> fill;
  final List<double> cross;
  final double Function() win;
  final int? Function() focus;
  final Set<int> hinted;
  final ColorScheme scheme;

  void _text(
    Canvas canvas,
    String t,
    Offset rightCenter,
    double fs,
    Color col, {
    bool alignRight = true,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: t,
        style: TextStyle(
          color: col,
          fontSize: fs,
          fontWeight: FontWeight.w700,
          height: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(
      canvas,
      Offset(
        alignRight ? rightCenter.dx - tp.width : rightCenter.dx - tp.width / 2,
        rightCenter.dy - tp.height / 2,
      ),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final n = c.size;
    final cs = size.width / geo.units;
    final ox = geo.gw * cs, oy = geo.gh * cs;
    final w = win();
    final gap = cs * 0.075 * (1 - w);
    final fs = cs * 0.46;

    // Ligne et colonne de la case touchée.
    final f = focus();
    if (f != null && w == 0) {
      final hl = Paint()..color = scheme.onSurface.withValues(alpha: 0.05);
      canvas.drawRect(Rect.fromLTWH(ox, oy + (f ~/ n) * cs, n * cs, cs), hl);
      canvas.drawRect(Rect.fromLTWH(ox + (f % n) * cs, oy, cs, n * cs), hl);
    }

    for (var i = 0; i < n * n; i++) {
      final r = i ~/ n, col = i % n;
      final cell = Rect.fromLTWH(ox + col * cs, oy + r * cs, cs, cs);
      final body = cell.deflate(gap);
      final rr = Radius.circular(cs * 0.2 * (1 - w * 0.8));
      // Case vide : une dalle discrète qui s'efface à la victoire.
      if (w < 1) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(body, rr),
          Paint()..color = scheme.surfaceContainerHigh.withValues(alpha: 1 - w),
        );
      }
      if (hinted.contains(i)) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(body, rr),
          Paint()..color = ZenColors.amber.withValues(alpha: 0.4),
        );
      }
      final fv = Curves.easeOutCubic.transform(fill[i].clamp(0.0, 1.0));
      if (fv > 0) {
        // L'image se révèle en vague douce, du coin haut-gauche au coin bas-droit.
        final diag = (r + col) / (2 * n - 2);
        final p = Curves.easeInOut.transform(
          (w * 1.7 - diag * 0.7).clamp(0.0, 1.0),
        );
        final picture = Color.lerp(ZenColors.jade, ZenColors.amber, diag)!;
        final color = Color.lerp(ZenColors.cream, picture, p)!;
        canvas.drawRRect(
          RRect.fromRectAndRadius(body.deflate(cs * 0.3 * (1 - fv)), rr),
          Paint()..color = color.withValues(alpha: fv),
        );
      }
      final xv = cross[i];
      if (xv > 0) {
        final a = xv * (1 - w);
        final m = cs * 0.3 + cs * 0.1 * (1 - xv);
        final paint = Paint()
          ..color = scheme.onSurfaceVariant.withValues(alpha: a)
          ..strokeWidth = cs * 0.09
          ..strokeCap = StrokeCap.round;
        final ctr = cell.center;
        canvas.drawLine(ctr + Offset(-m, -m), ctr + Offset(m, m), paint);
        canvas.drawLine(ctr + Offset(-m, m), ctr + Offset(m, -m), paint);
      }
    }

    // Repères tous les 5 : un trait discret entre deux dalles.
    if (w < 1 && n > 5) {
      final guide = Paint()
        ..color = scheme.outline.withValues(alpha: 0.55 * (1 - w))
        ..strokeWidth = cs * 0.04;
      for (var k = 5; k < n; k += 5) {
        canvas.drawLine(
          Offset(ox + k * cs, oy),
          Offset(ox + k * cs, oy + n * cs),
          guide,
        );
        canvas.drawLine(
          Offset(ox, oy + k * cs),
          Offset(ox + n * cs, oy + k * cs),
          guide,
        );
      }
    }

    // Indices : ils se grisent une fois la ligne satisfaite.
    final clueFade = 1 - w * 0.85;
    for (var line = 0; line < 2 * n; line++) {
      final isRow = line < n;
      final k = isRow ? line : line - n;
      final clues = c.targetClues(line);
      final done = c.lineDone(line);
      final color =
          (done
                  ? scheme.onSurfaceVariant.withValues(alpha: 0.35)
                  : scheme.onSurface)
              .withValues(alpha: (done ? 0.35 : 1) * clueFade);
      if (isRow) {
        var x = ox - cs * 0.25;
        for (var j = clues.length - 1; j >= 0; j--) {
          final wv = clues[j] >= 10 ? 0.86 : 0.52;
          _text(
            canvas,
            '${clues[j]}',
            Offset(x, oy + (k + 0.5) * cs),
            fs,
            color,
          );
          x -= wv * cs;
        }
      } else {
        var y = oy - cs * 0.22;
        for (var j = clues.length - 1; j >= 0; j--) {
          _text(
            canvas,
            '${clues[j]}',
            Offset(ox + (k + 0.5) * cs, y - cs * 0.28),
            fs,
            color,
            alignRight: false,
          );
          y -= cs * 0.56;
        }
      }
    }
  }

  @override
  bool shouldRepaint(_BoardPainter old) => true;
}
