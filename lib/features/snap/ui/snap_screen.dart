import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/engine/game_session.dart';
import '../../../core/theme/app_theme.dart';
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
  late final SnapController _c = SnapController(widget.puzzle);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GameScaffold(
    session: widget.session,
    controller: _c,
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
        onTap: _c.trail.length > 1 ? _c.undo : null,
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
  late final Ticker _ticker = createTicker(_onTick);
  Duration _last = Duration.zero;

  SnapController get c => widget.c;

  @override
  void initState() {
    super.initState();
    c.addListener(_onChange);
    // Reprise : le trait est affiché d'emblée, sans se redéployer depuis 0.
    _onChange(instant: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _anim.reduced = MediaQuery.disableAnimationsOf(context);
    if (_anim.reduced) {
      _ticker.stop();
      _anim.sync(c.trail, instant: true);
    }
  }

  void _onChange({bool instant = false}) {
    _anim.sync(c.trail, instant: instant);
    if (_anim.reduced) return;
    // Le ticker ne tourne que s'il y a un trait à animer.
    final need = c.trail.length > 1 || !_anim.settled;
    if (need && !_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _onTick(Duration t) {
    final dt = _last == Duration.zero
        ? 0.016
        : (t - _last).inMicroseconds / 1e6;
    _last = t;
    _anim.step(dt.clamp(0.0, 0.05));
    if (c.trail.length <= 1 && _anim.settled) _ticker.stop();
  }

  @override
  void dispose() {
    c.removeListener(_onChange);
    _ticker.dispose();
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 1,
    child: LayoutBuilder(
      builder: (context, box) {
        final cs = box.maxWidth / c.size;
        int? cellAt(Offset p) {
          final col = (p.dx / cs).floor(), r = (p.dy / cs).floor();
          if (col < 0 || r < 0 || col >= c.size || r >= c.size) return null;
          // Zone morte près des bords : évite les sauts en diagonale.
          final local = Offset(p.dx - col * cs, p.dy - r * cs);
          if (local.dx < cs * 0.12 ||
              local.dx > cs * 0.88 ||
              local.dy < cs * 0.12 ||
              local.dy > cs * 0.88) {
            return null;
          }
          return r * c.size + col;
        }

        return GestureDetector(
          onPanStart: (d) {
            final cell = cellAt(d.localPosition);
            if (cell != null) c.start(cell);
          },
          onPanUpdate: (d) {
            final cell = cellAt(d.localPosition);
            if (cell != null) c.moveTo(cell);
          },
          onPanEnd: (_) => c.end(),
          onTapUp: (d) {
            final cell = cellAt(d.localPosition);
            if (cell != null) c.start(cell);
          },
          child: CustomPaint(
            size: Size.square(box.maxWidth),
            painter: _SnapPainter(c, _anim, Theme.of(context).colorScheme),
          ),
        );
      },
    ),
  );
}

class _SnapPainter extends CustomPainter {
  _SnapPainter(this.c, this.anim, this.scheme)
    : super(repaint: Listenable.merge([c, anim]));

  final SnapController c;
  final SnapTrailAnim anim;
  final ColorScheme scheme;

  @override
  void paint(Canvas canvas, Size size) {
    final n = c.size;
    final cs = size.width / n;
    const accent = Color(0xFFF2B48C);
    Offset center(int i) => Offset((i % n + 0.5) * cs, (i ~/ n + 0.5) * cs);
    final hinted = c.hint?.cells.toSet() ?? const <int>{};
    final visited = c.trail.toSet();

    for (var i = 0; i < n * n; i++) {
      final rect = Rect.fromLTWH(
        (i % n) * cs,
        (i ~/ n) * cs,
        cs,
        cs,
      ).deflate(cs * 0.05);
      var color = scheme.surfaceContainerHigh;
      if (visited.contains(i)) color = accent.withValues(alpha: 0.16);
      if (hinted.contains(i)) color = ZenColors.amber.withValues(alpha: 0.5);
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
          final glow = anim.reduced
              ? 0.0
              : SnapTrailAnim.pulse(anim.flow, pos, len);
          base.color = Color.lerp(
            SnapTrailAnim.gradient(t),
            const Color(0xFFFFF3E6),
            glow * 0.55,
          )!;
          canvas.drawLine(a, b, base);
        }
      }
      // Pointe qui respire.
      final breath = anim.reduced
          ? 0.5
          : 0.5 + 0.5 * math.sin(anim.flow * 2 * math.pi * 2);
      canvas.drawCircle(
        pts.last,
        cs * (0.2 + 0.03 * breath),
        Paint()..color = const Color(0xFFFFF3E6).withValues(alpha: 0.85),
      );
    }

    for (final MapEntry(key: cell, value: number) in c.puzzle.numbers.entries) {
      final o = center(cell);
      canvas.drawCircle(o, cs * 0.3, Paint()..color = const Color(0xFFEDEDEF));
      final tp = TextPainter(
        text: TextSpan(
          text: '$number',
          style: TextStyle(
            color: ZenColors.ink,
            fontSize: cs * 0.28,
            fontWeight: FontWeight.w700,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, o - Offset(tp.width / 2, tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(_SnapPainter old) =>
      old.c != c || old.anim != anim || old.scheme != scheme;
}
