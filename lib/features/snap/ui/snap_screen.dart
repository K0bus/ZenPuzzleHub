import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/engine/game_session.dart';
import '../../../core/engine/game_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/board_semantics.dart';
import '../../../core/widgets/effects_clock.dart';
import '../../../core/widgets/game_scaffold.dart';
import '../../../core/widgets/puzzle_loader.dart';
import '../../../core/widgets/zen_ui.dart';
import '../engine/snap_engine.dart';
import '../state/snap_controller.dart';
import 'snap_trail_anim.dart';

class SnapScreen extends StatelessWidget {
  const SnapScreen({super.key, required this.session});

  final GameSession session;

  @override
  Widget build(BuildContext context) => PuzzleLoader<SnapPuzzle>(
    session: session,
    generate: SnapEngine.generate,
    builder: (context, p) => _SnapGame(session: session, puzzle: p),
  );
}

class _SnapGame extends StatefulWidget {
  const _SnapGame({required this.session, required this.puzzle});

  final GameSession session;
  final SnapPuzzle puzzle;

  @override
  State<_SnapGame> createState() => _SnapGameState();
}

class _SnapGameState extends State<_SnapGame> {
  late final SnapController _c = SnapController(widget.puzzle)
    ..resume(widget.session.saved);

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
    board: _Board(c: _c),
    progress: (_) => ProgressLine(
      label: '${_c.trail.length} / ${_c.size * _c.size} cases',
      value: _c.trail.length / (_c.size * _c.size),
    ),
    help: 'Glisse de 1 au dernier numéro, sans oublier de case',
    actions: () => [
      GameAction(
        icon: Icons.undo_rounded,
        label: 'Annuler',
        onTap: _c.canUndo ? _c.undo : null,
      ),
    ],
  );
}

class _Board extends StatefulWidget {
  const _Board({required this.c});

  final SnapController c;

  @override
  State<_Board> createState() => _BoardState();
}

class _BoardState extends State<_Board> with SingleTickerProviderStateMixin {
  final SnapTrailAnim _anim = SnapTrailAnim();
  late final EffectsClock _clock = EffectsClock(this)
    ..continuous = () => _anim.active || c.hint != null;
  late final SnapEffects _fx = SnapEffects(_clock);
  late final _NumberLabels _labels = _NumberLabels(c.puzzle.lastNumber);

  /// Dernier point du geste en cours.
  Offset? _finger;

  /// Date (horloge maîtresse) du dernier pas de l'animation du trait.
  double _last = 0;
  bool _won = false;

  SnapController get c => widget.c;

  @override
  void initState() {
    super.initState();
    // Reprise : le trait est affiché d'emblée, sans se redéployer depuis 0.
    _anim.sync(c.trail, instant: true);
    _won = c.status == GameStatus.won;
    c.addListener(_onChange);
    _clock.addListener(_step);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _clock.enabled = !MediaQuery.disableAnimationsOf(context);
    _anim.reduced = !_clock.enabled;
    if (_anim.reduced) {
      _anim.sync(c.trail, instant: true);
    } else {
      _clock.wake();
    }
  }

  void _onChange() {
    _anim.sync(c.trail);
    if (!_clock.enabled) return;
    // Le ticker redémarre depuis l'horloge figée : pas de saut de temps.
    if (!_clock.isAnimating) _last = _clock.now;
    if (!_won && c.status == GameStatus.won) {
      _won = true;
      _anim.rest();
      // La vague part quand le dernier pas est (presque) arrivé.
      final at = _clock.after(0.2);
      _fx.wonAt = at;
      _clock.schedule(at + snapWaveSeconds + 0.1);
    }
    _clock.wake();
  }

  void _step() {
    final now = _clock.now;
    _anim.step(math.min(now - _last, EffectsClock.maxStep));
    _last = now;
  }

  @override
  void dispose() {
    c.removeListener(_onChange);
    _clock.removeListener(_step);
    _clock.dispose();
    _anim.dispose();
    _labels.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 1,
    child: LayoutBuilder(
      builder: (context, box) {
        final cs = box.maxWidth / c.size;
        int? cellAt(Offset p, {double dead = 0}) {
          final col = (p.dx / cs).floor(), r = (p.dy / cs).floor();
          if (col < 0 || r < 0 || col >= c.size || r >= c.size) return null;
          // Zone morte près des bords : évite les sauts en diagonale.
          final local = Offset(p.dx - col * cs, p.dy - r * cs);
          if (local.dx < cs * dead ||
              local.dx > cs * (1 - dead) ||
              local.dy < cs * dead ||
              local.dy > cs * (1 - dead)) {
            return null;
          }
          return r * c.size + col;
        }

        return GestureDetector(
          // Chaque case a sa propre action (semanticsBuilder du peintre).
          excludeFromSemantics: true,
          // Le trait part de la case touchée, pas d'après le seuil.
          dragStartBehavior: DragStartBehavior.down,
          onPanStart: (d) {
            _finger = d.localPosition;
            final cell = cellAt(d.localPosition);
            if (cell != null) c.start(cell);
          },
          onPanUpdate: (d) {
            // On parcourt le segment depuis le dernier point pour ne sauter
            // aucune case quand le doigt va vite.
            final to = d.localPosition, from = _finger ?? to;
            final steps = ((to - from).distance / (cs / 8)).ceil().clamp(
              1,
              200,
            );
            for (var k = 1; k <= steps; k++) {
              final cell = cellAt(
                Offset.lerp(from, to, k / steps)!,
                dead: 0.12,
              );
              if (cell != null) c.moveTo(cell);
            }
            _finger = to;
          },
          onPanEnd: (_) {
            _finger = null;
            c.end();
          },
          onTapUp: (d) {
            final cell = cellAt(d.localPosition);
            if (cell != null) c.start(cell);
            c.end();
          },
          child: RepaintBoundary(
            // Un nouveau peintre à chaque pas, pour que les libellés
            // d'accessibilité suivent l'état.
            child: ListenableBuilder(
              listenable: c,
              builder: (context, _) => CustomPaint(
                size: Size.square(box.maxWidth),
                painter: _SnapPainter(
                  c,
                  _anim,
                  _clock,
                  _fx,
                  _labels,
                  Theme.of(context).colorScheme,
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// Numéros mis en page une seule fois par taille de case.
class _NumberLabels {
  _NumberLabels(this.count);

  final int count;
  List<TextPainter> _painters = const [];
  double _cell = 0;

  /// Numéro [number] (à partir de 1) pour des cases de côté [cell].
  TextPainter of(int number, double cell) {
    if (cell != _cell) {
      dispose();
      _cell = cell;
      _painters = [
        for (var k = 1; k <= count; k++)
          TextPainter(
            text: TextSpan(
              text: '$k',
              style: TextStyle(
                color: ZenColors.ink,
                fontSize: cell * 0.28,
                fontWeight: FontWeight.w700,
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout(),
      ];
    }
    return _painters[number - 1];
  }

  void dispose() {
    for (final p in _painters) {
      p.dispose();
    }
    _painters = const [];
  }
}

class _SnapPainter extends CustomPainter {
  _SnapPainter(this.c, this.anim, this.clock, this.fx, this.labels, this.scheme)
    : _spoken = [...c.trail, c.hint],
      super(repaint: Listenable.merge([c, anim, clock]));

  final SnapController c;
  final SnapTrailAnim anim;
  final EffectsClock clock;
  final SnapEffects fx;
  final _NumberLabels labels;
  final ColorScheme scheme;

  /// État lu par le lecteur d'écran : les libellés ne sont refaits que s'il
  /// change, jamais pendant une animation.
  final List<Object?> _spoken;

  @override
  void paint(Canvas canvas, Size size) {
    final n = c.size;
    final cs = size.width / n;
    const accent = Color(0xFFF2B48C);
    Offset center(int i) => Offset((i % n + 0.5) * cs, (i ~/ n + 0.5) * cs);
    final hinted = c.hint?.cells.toSet() ?? const <int>{};
    final visited = c.trail.toSet();
    // Indice qui respire ; vague de victoire le long du trait.
    final hintAlpha = 0.34 + 0.3 * fx.hintBreath();
    final wave = clock.phase(fx.wonAt, snapWaveSeconds);

    for (var i = 0; i < n * n; i++) {
      final rect = Rect.fromLTWH(
        (i % n) * cs,
        (i ~/ n) * cs,
        cs,
        cs,
      ).deflate(cs * 0.05);
      var color = scheme.surfaceContainerHigh;
      if (visited.contains(i)) color = accent.withValues(alpha: 0.16);
      if (hinted.contains(i)) {
        color = ZenColors.amber.withValues(alpha: hintAlpha);
      }
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(cs * 0.24)),
        Paint()..color = color,
      );
    }

    final pts = anim.points(center);
    if (pts.length > 1) {
      final len = anim.shown;
      final base = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = cs * 0.34
        ..strokeCap = StrokeCap.round;
      const sub = 3; // sous-segments par pas, pour un dégradé fluide
      for (var i = 0; i < pts.length - 1; i++) {
        for (var j = 0; j < sub; j++) {
          final a = Offset.lerp(pts[i], pts[i + 1], j / sub)!;
          final b = Offset.lerp(pts[i], pts[i + 1], (j + 1) / sub)!;
          final pos = i + (j + 0.5) / sub;
          final t = len <= 0 ? 0.0 : (pos / len).clamp(0.0, 1.0);
          final flow = anim.energy == 0
              ? 0.0
              : SnapTrailAnim.pulse(anim.flow, pos, len) * 0.55 * anim.energy;
          final win = wave < 1
              ? SnapTrailAnim.pulse(wave, pos, len) * 0.9
              : 0.0;
          base.color = Color.lerp(
            SnapTrailAnim.gradient(t),
            const Color(0xFFFFF3E6),
            math.max(flow, win),
          )!;
          canvas.drawLine(a, b, base);
        }
      }
      // Pointe qui respire.
      final breath =
          0.5 + 0.5 * anim.energy * math.sin(anim.flow * 2 * math.pi * 2);
      canvas.drawCircle(
        pts.last,
        cs * (0.2 + 0.03 * breath),
        Paint()..color = const Color(0xFFFFF3E6).withValues(alpha: 0.85),
      );
    }

    for (final MapEntry(key: cell, value: number) in c.puzzle.numbers.entries) {
      final o = center(cell);
      canvas.drawCircle(o, cs * 0.3, Paint()..color = const Color(0xFFEDEDEF));
      final tp = labels.of(number, cs);
      tp.paint(canvas, o - Offset(tp.width / 2, tp.height / 2));
    }
  }

  /// Au lieu de tracer, on touche les cases une à une : la voisine prolonge le
  /// trait, une case du trait le raccourcit.
  @override
  SemanticsBuilderCallback get semanticsBuilder => (size) {
    final n = c.size;
    final cs = size.width / n;
    final hinted = c.hint?.cells ?? const <int>[];
    return [
      for (var i = 0; i < n * n; i++)
        boardNode(
          Rect.fromLTWH(i % n * cs, i ~/ n * cs, cs, cs),
          cellLabel(i, n, [
            if (c.puzzle.numbers[i] case final number?) 'numéro $number',
            if (c.trail.isNotEmpty && c.trail.last == i)
              'bout du trait'
            else if (c.trail.contains(i))
              'dans le trait'
            else
              'vide',
            if (hinted.contains(i)) 'indice',
          ]),
          onTap: c.canTouch(i) ? () => c.touch(i) : null,
        ),
    ];
  };

  @override
  bool shouldRebuildSemantics(_SnapPainter old) =>
      old.c != c || !listEquals(old._spoken, _spoken);

  @override
  bool shouldRepaint(_SnapPainter old) =>
      old.c != c ||
      old.anim != anim ||
      old.clock != clock ||
      old.fx != fx ||
      old.scheme != scheme;
}
