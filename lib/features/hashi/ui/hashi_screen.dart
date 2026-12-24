import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/engine/game_controller.dart';
import '../../../core/engine/game_session.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/game_scaffold.dart';
import '../../../core/widgets/puzzle_loader.dart';
import '../../../core/widgets/zen_ui.dart';
import '../engine/hashi_engine.dart';
import '../state/hashi_controller.dart';

class HashiScreen extends StatelessWidget {
  const HashiScreen({super.key, required this.session});

  final GameSession session;

  @override
  Widget build(BuildContext context) => PuzzleLoader<HashiPuzzle>(
    session: session,
    generate: HashiEngine.generate,
    builder: (context, p) => _HashiGame(session: session, puzzle: p),
  );
}

class _HashiGame extends StatefulWidget {
  const _HashiGame({required this.session, required this.puzzle});

  final GameSession session;
  final HashiPuzzle puzzle;

  @override
  State<_HashiGame> createState() => _HashiGameState();
}

class _HashiGameState extends State<_HashiGame> {
  late final HashiController _c = HashiController(widget.puzzle);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GameScaffold(
    session: widget.session,
    controller: _c,
    winDelay: const Duration(milliseconds: 1100),
    progress: (_) {
      final d = _c.degrees;
      var done = 0;
      for (var i = 0; i < d.length; i++) {
        if (d[i] == widget.puzzle.islands[i].n) done++;
      }
      return ProgressLine(
        label: '$done / ${d.length} îles comblées',
        value: done / d.length,
        color: ZenColors.jade,
      );
    },
    help: 'Touche deux îles voisines, ou glisse de l’une à l’autre',
    actions: () => [
      GameAction(
        icon: Icons.undo_rounded,
        label: 'Annuler',
        onTap: _c.canUndo ? _c.undo : null,
      ),
    ],
    board: _Board(c: _c),
  );
}

class _Board extends StatefulWidget {
  const _Board({required this.c});

  final HashiController c;

  @override
  State<_Board> createState() => _BoardState();
}

class _BoardState extends State<_Board> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_onTick);
  Duration _last = Duration.zero;
  bool _reduced = false;

  /// Ponts affichés (0..2, fractionnaire pendant le tracé).
  late final List<double> _shown = [for (final n in c.counts) n.toDouble()];

  /// Remplissage vert de chaque île (0..1).
  late final List<double> _glow = [
    for (var i = 0; i < c.puzzle.islands.length; i++)
      c.isSatisfied(i) ? 1.0 : 0.0,
  ];
  double _flash = 0;
  int _seenRefusals = 0;

  /// Progression de la célébration (0 : pas commencée, 1 : finie).
  double _win = 0;

  int? _selected;
  int? _dragFrom;
  Offset? _dragPos;

  HashiController get c => widget.c;

  @override
  void initState() {
    super.initState();
    c.addListener(_onChange);
    _win = c.status == GameStatus.won ? 1 : 0;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
    if (_reduced) _settle();
  }

  @override
  void dispose() {
    c.removeListener(_onChange);
    _ticker.dispose();
    super.dispose();
  }

  void _settle() {
    for (var e = 0; e < _shown.length; e++) {
      _shown[e] = c.counts[e].toDouble();
    }
    for (var i = 0; i < _glow.length; i++) {
      _glow[i] = c.isSatisfied(i) ? 1.0 : 0.0;
    }
    _flash = 0;
    if (c.status == GameStatus.won) _win = 1;
  }

  void _onChange() {
    if (c.refusals != _seenRefusals) {
      _seenRefusals = c.refusals;
      _flash = _reduced ? 0 : 1;
    }
    if (c.status == GameStatus.won && _win == 0 && _reduced) _win = 1;
    if (_reduced) {
      _settle();
      setState(() {});
      return;
    }
    if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
    setState(() {});
  }

  void _onTick(Duration t) {
    final dt = _last == Duration.zero
        ? 0.016
        : ((t - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = t;
    var busy = false;
    // Un pont se trace en ~0,2 s, un trait à la fois.
    final step = dt * 5;
    for (var e = 0; e < _shown.length; e++) {
      final target = c.counts[e].toDouble();
      final diff = target - _shown[e];
      if (diff.abs() <= step) {
        _shown[e] = target;
      } else {
        _shown[e] += diff.sign * step;
        busy = true;
      }
    }
    for (var i = 0; i < _glow.length; i++) {
      final target = c.isSatisfied(i) ? 1.0 : 0.0;
      final diff = target - _glow[i];
      if (diff.abs() <= dt * 5) {
        _glow[i] = target;
      } else {
        _glow[i] += diff.sign * dt * 5;
        busy = true;
      }
    }
    if (_flash > 0) {
      _flash = math.max(0, _flash - dt * 2.5);
      busy = true;
    }
    if (c.status == GameStatus.won && _win < 1) {
      _win = math.min(1, _win + dt / 1.0);
      busy = true;
    } else if (c.status == GameStatus.won) {
      _win = 1;
    }
    if (!busy) _ticker.stop();
    setState(() {});
  }

  // --- Gestes -------------------------------------------------------------

  double _cell = 1;

  Offset _centre(int i) {
    final isl = c.puzzle.islands[i];
    return Offset((isl.x + 0.5) * _cell, (isl.y + 0.5) * _cell);
  }

  int? _islandAt(Offset p, {double reach = 0.55}) {
    int? best;
    var bestD = reach * _cell;
    for (var i = 0; i < c.puzzle.islands.length; i++) {
      final d = (_centre(i) - p).distance;
      if (d <= bestD) {
        bestD = d;
        best = i;
      }
    }
    return best;
  }

  /// Arête dont le segment passe près de [p] (appui sur un pont ou un vide).
  int? _edgeAt(Offset p) {
    int? best;
    var bestD = 0.3 * _cell;
    for (var e = 0; e < c.puzzle.edges.length; e++) {
      final ed = c.puzzle.edges[e];
      final a = _centre(ed.a), b = _centre(ed.b);
      final t = ed.horizontal
          ? ((p.dx - a.dx) / (b.dx - a.dx)).clamp(0.0, 1.0)
          : ((p.dy - a.dy) / (b.dy - a.dy)).clamp(0.0, 1.0);
      final q = Offset.lerp(a, b, t)!;
      final d = (q - p).distance;
      if (d < bestD) {
        bestD = d;
        best = e;
      }
    }
    return best;
  }

  void _tap(Offset p) {
    if (c.isOver) return;
    final i = _islandAt(p);
    if (i != null) {
      final sel = _selected;
      if (sel == null || sel == i) {
        setState(() => _selected = sel == i ? null : i);
      } else if (!c.cycleBetween(sel, i)) {
        setState(() => _selected = i);
      }
      return;
    }
    final e = _edgeAt(p);
    if (e != null) {
      setState(() => _selected = null);
      c.cycle(e);
      return;
    }
    setState(() => _selected = null);
  }

  void _panStart(Offset p) {
    if (c.isOver) return;
    _dragFrom = _islandAt(p, reach: 0.7);
    _dragPos = p;
    if (_dragFrom != null) setState(() => _selected = null);
  }

  void _panUpdate(Offset p) {
    final from = _dragFrom;
    if (from == null) return;
    final to = _islandAt(p);
    if (to != null && to != from && c.cycleBetween(from, to)) {
      _dragFrom = null;
      _dragPos = null;
      setState(() {});
      return;
    }
    setState(() => _dragPos = p);
  }

  void _panEnd() {
    if (_dragFrom == null) return;
    setState(() {
      _dragFrom = null;
      _dragPos = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final p = c.puzzle;
    return AspectRatio(
      aspectRatio: p.width / p.height,
      child: LayoutBuilder(
        builder: (context, box) {
          _cell = box.maxWidth / p.width;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) => _tap(d.localPosition),
            onPanStart: (d) => _panStart(d.localPosition),
            onPanUpdate: (d) => _panUpdate(d.localPosition),
            onPanEnd: (_) => _panEnd(),
            onPanCancel: _panEnd,
            child: CustomPaint(
              size: Size(box.maxWidth, box.maxWidth * p.height / p.width),
              painter: _HashiPainter(
                c: c,
                shown: List.of(_shown),
                glow: List.of(_glow),
                flash: _flash,
                win: _win,
                selected: _selected,
                dragFrom: _dragFrom,
                dragPos: _dragPos,
                scheme: scheme,
                counts: List.of(c.counts),
                degrees: c.degrees,
                hinted: c.hint?.cells.toSet() ?? const <int>{},
                refused: c.refusedEdge,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _HashiPainter extends CustomPainter {
  _HashiPainter({
    required this.c,
    required this.shown,
    required this.glow,
    required this.flash,
    required this.win,
    required this.selected,
    required this.dragFrom,
    required this.dragPos,
    required this.scheme,
    required this.counts,
    required this.degrees,
    required this.hinted,
    required this.refused,
  });

  final HashiController c;
  final List<double> shown;
  final List<double> glow;
  final double flash;
  final double win;
  final int? selected;
  final int? dragFrom;
  final Offset? dragPos;
  final ColorScheme scheme;
  final List<int> counts;
  final List<int> degrees;
  final Set<int> hinted;
  final int? refused;

  @override
  void paint(Canvas canvas, Size size) {
    final p = c.puzzle;
    final cs = size.width / p.width;
    Offset centre(int i) =>
        Offset((p.islands[i].x + 0.5) * cs, (p.islands[i].y + 0.5) * cs);
    final r = cs * 0.38;
    final lineW = math.max(2.0, cs * 0.07);

    // Pastilles discrètes aux nœuds de la grille.
    final dot = Paint()..color = scheme.outlineVariant.withValues(alpha: 0.6);
    for (var y = 0; y < p.height; y++) {
      for (var x = 0; x < p.width; x++) {
        canvas.drawCircle(
          Offset((x + 0.5) * cs, (y + 0.5) * cs),
          cs * 0.03,
          dot,
        );
      }
    }

    // Voisines possibles de l'île choisie.
    final sel = selected ?? dragFrom;
    if (sel != null) {
      for (final o in c.neighbours(sel)) {
        canvas.drawCircle(
          centre(o),
          r + cs * 0.08,
          Paint()
            ..color = ZenColors.amber.withValues(alpha: 0.35)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
    }

    // Ponts.
    for (var e = 0; e < p.edges.length; e++) {
      final s = shown[e];
      if (s <= 0.001) continue;
      final ed = p.edges[e];
      final a = centre(ed.a), b = centre(ed.b);
      final dir = (b - a) / (b - a).distance;
      final nrm = Offset(-dir.dy, dir.dx);
      final okBoth =
          degrees[ed.a] == p.islands[ed.a].n &&
          degrees[ed.b] == p.islands[ed.b].n;
      final over =
          degrees[ed.a] > p.islands[ed.a].n ||
          degrees[ed.b] > p.islands[ed.b].n;
      final color = win > 0
          ? Color.lerp(scheme.onSurfaceVariant, ZenColors.jade, win)!
          : over
          ? ZenColors.error.withValues(alpha: 0.75)
          : okBoth
          ? ZenColors.jade
          : scheme.onSurfaceVariant;
      final paint = Paint()
        ..color = color
        ..strokeWidth = lineW
        ..strokeCap = StrokeCap.round;
      final d = cs * 0.085 * (s - 1).clamp(0.0, 1.0);
      final first = s.clamp(0.0, 1.0);
      final second = (s - 1).clamp(0.0, 1.0);
      canvas.drawLine(a - nrm * d, a + (b - a) * first - nrm * d, paint);
      if (second > 0) {
        canvas.drawLine(a + nrm * d, a + (b - a) * second + nrm * d, paint);
      }
    }

    // Refus : un trait rouge qui s'efface.
    if (flash > 0 && refused != null) {
      final ed = p.edges[refused!];
      canvas.drawLine(
        centre(ed.a),
        centre(ed.b),
        Paint()
          ..color = ZenColors.error.withValues(alpha: 0.6 * flash)
          ..strokeWidth = lineW
          ..strokeCap = StrokeCap.round,
      );
    }

    // Trait de glissement.
    if (dragFrom != null && dragPos != null) {
      canvas.drawLine(
        centre(dragFrom!),
        dragPos!,
        Paint()
          ..color = ZenColors.amber.withValues(alpha: 0.6)
          ..strokeWidth = lineW
          ..strokeCap = StrokeCap.round,
      );
    }

    // Îles.
    for (var i = 0; i < p.islands.length; i++) {
      final isl = p.islands[i];
      final o = centre(i);
      final g = glow[i];
      final excess = degrees[i] > isl.n;
      // Petite vague à la victoire, du coin haut-gauche vers le bas-droit.
      final phase = (win * 1.6 - (isl.x + isl.y) / (p.width + p.height)).clamp(
        0.0,
        1.0,
      );
      final pulse = win > 0 && win < 1
          ? 1 + 0.14 * math.sin(phase * math.pi)
          : 1.0;
      final radius = r * pulse;
      final base = hinted.contains(i)
          ? Color.alphaBlend(
              ZenColors.amber.withValues(alpha: 0.35),
              scheme.surfaceContainerHigh,
            )
          : scheme.surfaceContainerHigh;
      canvas.drawCircle(
        o,
        radius,
        Paint()..color = Color.lerp(base, ZenColors.jade, g)!,
      );
      final ring = i == selected || i == dragFrom
          ? ZenColors.amber
          : excess
          ? ZenColors.error
          : Color.lerp(scheme.outline, ZenColors.jade, g)!;
      canvas.drawCircle(
        o,
        radius,
        Paint()
          ..color = ring
          ..style = PaintingStyle.stroke
          ..strokeWidth = i == selected || i == dragFrom ? 3 : 2,
      );
      final tp = TextPainter(
        text: TextSpan(
          text: '${isl.n}',
          style: TextStyle(
            fontSize: cs * 0.42,
            fontWeight: FontWeight.w700,
            color: Color.lerp(
              excess ? ZenColors.error : scheme.onSurface,
              const Color(0xFF04140F),
              g,
            ),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, o - Offset(tp.width / 2, tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(_HashiPainter old) => true;
}
