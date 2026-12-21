import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../state/sudoku_controller.dart';

class SudokuBoardView extends StatelessWidget {
  const SudokuBoardView({super.key, required this.controller});

  final SudokuController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, box) {
          final cell = box.maxWidth / controller.size;
          return GestureDetector(
            onTapDown: (d) {
              final c = (d.localPosition.dx / cell).floor().clamp(
                0,
                controller.size - 1,
              );
              final r = (d.localPosition.dy / cell).floor().clamp(
                0,
                controller.size - 1,
              );
              controller.select(r * controller.size + c);
            },
            child: CustomPaint(
              size: Size.square(box.maxWidth),
              painter: _SudokuPainter(controller, theme.colorScheme),
            ),
          );
        },
      ),
    );
  }
}

class _SudokuPainter extends CustomPainter {
  _SudokuPainter(this.c, this.scheme) : super(repaint: c);

  final SudokuController c;
  final ColorScheme scheme;

  @override
  void paint(Canvas canvas, Size size) {
    final spec = c.spec;
    final n = spec.size;
    final cs = size.width / n;
    final outer = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(12),
    );
    canvas.save();
    canvas.clipRRect(outer);
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = scheme.surfaceContainer,
    );

    final sel = c.selected;
    final hintCells = c.hint?.cells.toSet() ?? const <int>{};
    final accent = scheme.primary;
    for (var i = 0; i < spec.cellCount; i++) {
      final r = i ~/ n, col = i % n;
      final rect = Rect.fromLTWH(col * cs, r * cs, cs, cs);
      final layers = <Color>[];
      if (spec.irregular) {
        layers.add(
          ZenColors.regions[spec.regions[i] % ZenColors.regions.length]
              .withValues(
                alpha: scheme.brightness == Brightness.dark ? 0.22 : 0.5,
              ),
        );
      }
      if (spec.diagonals && (r == col || r + col == n - 1)) {
        layers.add(accent.withValues(alpha: 0.1));
      }
      final active = c.activeDigit;
      if (sel != null && i != sel) {
        final sr = sel ~/ n, sc = sel % n;
        if (r == sr || col == sc || spec.regions[i] == spec.regions[sel]) {
          layers.add(accent.withValues(alpha: 0.07));
        }
      }
      if (active != null && c.values[i] == active) {
        layers.add(accent.withValues(alpha: 0.28));
      }
      if (i == sel) layers.add(accent.withValues(alpha: 0.32));
      if (hintCells.contains(i)) {
        layers.add(ZenColors.amber.withValues(alpha: 0.35));
      }
      if (c.errorCell == i) layers.add(ZenColors.error.withValues(alpha: 0.35));
      for (final color in layers) {
        canvas.drawRect(rect, Paint()..color = color);
      }
    }

    final thin = Paint()
      ..color = scheme.outlineVariant
      ..strokeWidth = 1;
    for (var k = 1; k < n; k++) {
      canvas.drawLine(Offset(k * cs, 0), Offset(k * cs, size.height), thin);
      canvas.drawLine(Offset(0, k * cs), Offset(size.width, k * cs), thin);
    }
    final thick = Paint()
      ..color = scheme.outline
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < spec.cellCount; i++) {
      final r = i ~/ n, col = i % n;
      if (col < n - 1 && spec.regions[i] != spec.regions[i + 1]) {
        canvas.drawLine(
          Offset((col + 1) * cs, r * cs),
          Offset((col + 1) * cs, (r + 1) * cs),
          thick,
        );
      }
      if (r < n - 1 && spec.regions[i] != spec.regions[i + n]) {
        canvas.drawLine(
          Offset(col * cs, (r + 1) * cs),
          Offset((col + 1) * cs, (r + 1) * cs),
          thick,
        );
      }
    }

    final noteCols = n == 9 ? 3 : 3;
    final noteRows = n == 9 ? 3 : 2;
    for (var i = 0; i < spec.cellCount; i++) {
      final r = i ~/ n, col = i % n;
      final v = c.values[i];
      if (v != 0) {
        _text(
          canvas,
          '$v',
          Offset((col + 0.5) * cs, (r + 0.5) * cs),
          cs * 0.58,
          c.isGiven(i) ? scheme.onSurface : accent,
          c.isGiven(i) ? FontWeight.w600 : FontWeight.w500,
        );
      } else if (c.notes[i] != 0) {
        for (var d = 1; d <= n; d++) {
          if (c.notes[i] & (1 << (d - 1)) == 0) continue;
          final nr = (d - 1) ~/ noteCols, nc = (d - 1) % noteCols;
          final center = Offset(
            col * cs + (nc + 0.5) * cs / noteCols,
            r * cs + (nr + 0.5) * cs / noteRows,
          );
          final isActive = d == c.activeDigit;
          if (isActive) {
            canvas.drawCircle(
              center,
              cs * 0.15,
              Paint()..color = accent.withValues(alpha: 0.3),
            );
          }
          _text(
            canvas,
            '$d',
            center,
            cs * 0.26,
            isActive ? accent : scheme.onSurfaceVariant,
            isActive ? FontWeight.w800 : FontWeight.w500,
          );
        }
      }
    }
    canvas.restore();
    canvas.drawRRect(
      outer,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0
        ..color = Colors.transparent,
    );
  }

  void _text(
    Canvas canvas,
    String s,
    Offset center,
    double fontSize,
    Color color,
    FontWeight weight,
  ) {
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(color: color, fontSize: fontSize, fontWeight: weight),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(_SudokuPainter old) => old.c != c || old.scheme != scheme;
}
