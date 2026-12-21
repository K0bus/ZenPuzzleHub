import 'package:material_ui/material_ui.dart';

import '../../../core/engine/game_session.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/game_scaffold.dart';
import '../../../core/widgets/puzzle_loader.dart';
import '../../../core/widgets/zen_ui.dart';
import '../engine/snap_engine.dart';
import '../state/snap_controller.dart';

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

class _Board extends StatelessWidget {
  const _Board({required this.c});

  final SnapController c;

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
            painter: _SnapPainter(c, Theme.of(context).colorScheme),
          ),
        );
      },
    ),
  );
}

class _SnapPainter extends CustomPainter {
  _SnapPainter(this.c, this.scheme) : super(repaint: c);

  final SnapController c;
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

    if (c.trail.length > 1) {
      final path = Path()
        ..moveTo(center(c.trail.first).dx, center(c.trail.first).dy);
      for (final i in c.trail.skip(1)) {
        path.lineTo(center(i).dx, center(i).dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = cs * 0.34
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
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
  bool shouldRepaint(_SnapPainter old) => old.c != c || old.scheme != scheme;
}
