import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/engine/game_session.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/game_scaffold.dart';
import '../../../core/widgets/puzzle_loader.dart';
import '../../../core/widgets/zen_ui.dart';
import '../engine/kings_engine.dart';
import '../state/kings_controller.dart';

class KingsScreen extends StatelessWidget {
  const KingsScreen({super.key, required this.session});

  final GameSession session;

  @override
  Widget build(BuildContext context) => PuzzleLoader<KingsPuzzle>(
    session: session,
    generate: KingsEngine.generate,
    builder: (context, p) => _KingsGame(session: session, puzzle: p),
  );
}

class _KingsGame extends StatefulWidget {
  const _KingsGame({required this.session, required this.puzzle});

  final GameSession session;
  final KingsPuzzle puzzle;

  @override
  State<_KingsGame> createState() => _KingsGameState();
}

class _KingsGameState extends State<_KingsGame> {
  late final KingsController _c = KingsController(widget.puzzle);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GameScaffold(
    session: widget.session,
    controller: _c,
    frame: BoardFrame.none,
    progress: (_) => ProgressLine(
      label: '${_c.kings.length} / ${_c.size} rois',
      value: _c.kings.length / _c.size,
    ),
    help: 'Touche : repère · double touche : roi · glisse : repères',
    board: ListenableBuilder(
      listenable: _c,
      builder: (context, _) => _Board(c: _c),
    ),
  );
}

class _Board extends StatefulWidget {
  const _Board({required this.c});

  final KingsController c;

  @override
  State<_Board> createState() => _BoardState();
}

class _BoardState extends State<_Board> {
  /// Pendant un glisser : vrai si on pose des ronds, faux si on les efface.
  bool _adding = true;
  Offset? _last;

  KingsController get c => widget.c;

  int? _cellAt(Offset p, double cs) {
    final col = (p.dx / cs).floor(), r = (p.dy / cs).floor();
    if (col < 0 || r < 0 || col >= c.size || r >= c.size) return null;
    return r * c.size + col;
  }

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 1,
    child: LayoutBuilder(
      builder: (context, box) {
        final side = box.biggest.shortestSide;
        final cs = side / c.size;
        return GestureDetector(
          // Le glisser part de la case touchée, pas d'après le seuil.
          dragStartBehavior: DragStartBehavior.down,
          onTapUp: (d) {
            final i = _cellAt(d.localPosition, cs);
            if (i != null) c.tap(i);
          },
          onLongPressStart: (d) {
            final i = _cellAt(d.localPosition, cs);
            if (i != null) c.longPress(i);
          },
          onPanStart: (d) {
            final i = _cellAt(d.localPosition, cs);
            if (i == null) return;
            _adding = c.marks[i] != KingMark.dot;
            _last = d.localPosition;
            c.paintDot(i, add: _adding);
          },
          onPanUpdate: (d) {
            // On parcourt le segment depuis le dernier point pour ne
            // sauter aucune case quand le doigt va vite.
            final from = _last ?? d.localPosition;
            final to = d.localPosition;
            final steps = ((to - from).distance / (cs / 4)).ceil().clamp(
              1,
              200,
            );
            for (var k = 1; k <= steps; k++) {
              final i = _cellAt(Offset.lerp(from, to, k / steps)!, cs);
              if (i != null) c.paintDot(i, add: _adding);
            }
            _last = to;
          },
          onPanEnd: (_) => _last = null,
          child: CustomPaint(
            size: Size.square(side),
            painter: _KingsPainter(c, Theme.of(context).colorScheme),
          ),
        );
      },
    ),
  );
}

class _KingsPainter extends CustomPainter {
  _KingsPainter(this.c, this.scheme) : super(repaint: c);

  final KingsController c;
  final ColorScheme scheme;

  @override
  void paint(Canvas canvas, Size size) {
    final n = c.size;
    final cs = size.width / n;
    final regions = c.puzzle.regions;
    final hinted = c.hint?.cells.toSet() ?? const <int>{};
    final outer = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(12),
    );
    canvas.save();
    canvas.clipRRect(outer);
    for (var i = 0; i < n * n; i++) {
      final rect = Rect.fromLTWH((i % n) * cs, (i ~/ n) * cs, cs, cs);
      var color = ZenColors.regions[regions[i] % ZenColors.regions.length];
      if (hinted.contains(i)) {
        color = Color.alphaBlend(ZenColors.amber.withValues(alpha: 0.6), color);
      }
      if (c.errorCell == i) {
        color = Color.alphaBlend(
          ZenColors.error.withValues(alpha: 0.55),
          color,
        );
      }
      canvas.drawRect(rect, Paint()..color = color);
    }
    final thin = Paint()
      ..color = ZenColors.ink.withValues(alpha: 0.15)
      ..strokeWidth = 1;
    for (var k = 1; k < n; k++) {
      canvas.drawLine(Offset(k * cs, 0), Offset(k * cs, size.height), thin);
      canvas.drawLine(Offset(0, k * cs), Offset(size.width, k * cs), thin);
    }
    final thick = Paint()
      ..color = ZenColors.ink.withValues(alpha: 0.85)
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < n * n; i++) {
      final r = i ~/ n, col = i % n;
      if (col < n - 1 && regions[i] != regions[i + 1]) {
        canvas.drawLine(
          Offset((col + 1) * cs, r * cs),
          Offset((col + 1) * cs, (r + 1) * cs),
          thick,
        );
      }
      if (r < n - 1 && regions[i] != regions[i + n]) {
        canvas.drawLine(
          Offset(col * cs, (r + 1) * cs),
          Offset((col + 1) * cs, (r + 1) * cs),
          thick,
        );
      }
    }
    for (var i = 0; i < n * n; i++) {
      final center = Offset((i % n + 0.5) * cs, (i ~/ n + 0.5) * cs);
      if (c.marks[i] == KingMark.king) {
        _paintCrown(
          canvas,
          Rect.fromCenter(center: center, width: cs * 0.6, height: cs * 0.6),
        );
      } else if (c.hasDot(i)) {
        // Rond manuel un peu plus marqué que le rond déduit d'un roi.
        final manual = c.marks[i] == KingMark.dot;
        canvas.drawCircle(
          center,
          cs * 0.09,
          Paint()..color = ZenColors.ink.withValues(alpha: manual ? 0.7 : 0.4),
        );
      }
    }
    canvas.restore();
    canvas.drawRRect(
      outer,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = ZenColors.ink.withValues(alpha: 0.85),
    );
  }

  void _paintCrown(Canvas canvas, Rect r) {
    final w = r.width, h = r.height;
    final p = Path()
      ..moveTo(r.left + w * 0.08, r.top + h * 0.8)
      ..lineTo(r.left, r.top + h * 0.25)
      ..lineTo(r.left + w * 0.3, r.top + h * 0.5)
      ..lineTo(r.left + w * 0.5, r.top + h * 0.12)
      ..lineTo(r.left + w * 0.7, r.top + h * 0.5)
      ..lineTo(r.right, r.top + h * 0.25)
      ..lineTo(r.left + w * 0.92, r.top + h * 0.8)
      ..close();
    final paint = Paint()..color = ZenColors.ink;
    canvas.drawPath(p, paint);
    canvas.drawRRect(
      RRect.fromLTRBR(
        r.left + w * 0.08,
        r.top + h * 0.86,
        r.left + w * 0.92,
        r.bottom,
        Radius.circular(h * 0.05),
      ),
      paint,
    );
  }

  @override
  bool shouldRepaint(_KingsPainter old) => old.c != c || old.scheme != scheme;
}
