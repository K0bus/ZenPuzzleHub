import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../features/arrows/engine/arrows_engine.dart';
import '../../features/arrows/ui/arrows_painting.dart';
import '../../features/mahjong/engine/mahjong_engine.dart';
import '../engine/difficulty.dart';
import '../seed/prng.dart';
import '../progress/game_kind.dart';
import '../theme/app_theme.dart';

/// Vignette d'un mode de jeu, dessinée à partir de ses vraies règles.
class VariantArt extends StatelessWidget {
  const VariantArt({super.key, required this.kind, required this.variant});

  final GameKind kind;
  final String variant;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xFF141417),
      borderRadius: BorderRadius.circular(18),
    ),
    child: CustomPaint(painter: _VariantPainter(kind, variant)),
  );
}

class _VariantPainter extends CustomPainter {
  _VariantPainter(this.kind, this.variant);

  final GameKind kind;
  final String variant;

  @override
  void paint(Canvas canvas, Size size) {
    switch (kind) {
      case GameKind.mahjong:
        _mahjong(canvas, size);
      case GameKind.sudoku:
        _sudoku(canvas, size);
      case GameKind.arrows:
        _arrows(canvas, size);
      case GameKind.slide:
        _slide(canvas, size);
      case GameKind.binary:
        _binary(canvas, size);
      default:
        break;
    }
  }

  void _mahjong(Canvas canvas, Size size) {
    final slots = MahjongLayouts.byId(variant);
    final minX = slots.map((s) => s.x).reduce(math.min);
    final minY = slots.map((s) => s.y).reduce(math.min);
    final spanX = (slots.map((s) => s.x).reduce(math.max) - minX) / 2 + 1;
    final spanY = (slots.map((s) => s.y).reduce(math.max) - minY) / 2 + 1;
    final maxZ = slots.map((s) => s.z).reduce(math.max);
    final box = size.shortestSide * 0.78;
    final tw = math.min(box * size.aspectRatio / spanX, box / (spanY * 1.3));
    final th = tw * 1.3;
    final depth = tw * 0.16;
    final w = spanX * tw + maxZ * depth, h = spanY * th + maxZ * depth;
    final origin = Offset((size.width - w) / 2, (size.height - h) / 2);
    final sorted = [...slots]
      ..sort(
        (a, b) => a.z != b.z ? a.z - b.z : (a.y != b.y ? a.y - b.y : a.x - b.x),
      );
    for (final s in sorted) {
      final r = Rect.fromLTWH(
        origin.dx + (s.x - minX) / 2 * tw + (maxZ - s.z) * depth,
        origin.dy + (s.y - minY) / 2 * th + (maxZ - s.z) * depth,
        tw,
        th,
      ).deflate(tw * 0.06);
      final light = 0.55 + 0.45 * (maxZ == 0 ? 1 : s.z / maxZ);
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, Radius.circular(tw * 0.18)),
        Paint()
          ..color = Color.lerp(
            const Color(0xFF6E6858),
            ZenColors.cream,
            light,
          )!,
      );
    }
  }

  static final _arrowSamples = <String, ArrowsPuzzle>{};

  void _arrows(Canvas canvas, Size size) {
    final puzzle = _arrowSamples.putIfAbsent(
      variant,
      () => ArrowsEngine.generateWith(
        Prng(variant == 'relief' ? 4 : 21),
        Difficulty.easy,
        relief: variant == 'relief',
      ),
    );
    final box = size * 0.84;
    final view = ArrowsView(puzzle, box);
    canvas.save();
    canvas.translate(
      (size.width - view.size.width) / 2,
      (size.height - view.size.height) / 2,
    );
    view.paint(canvas, dot: const Color(0xFF6A6A73), removed: const {});
    canvas.restore();
  }

  /// Grille de [n] cases arrondies, centrée : appelle [cell] pour chacune.
  void _tiles(Size size, int n, void Function(int index, Rect rect) cell) {
    final side = size.shortestSide * 0.74;
    final cs = side / n;
    final origin = size.center(Offset.zero) - Offset(side / 2, side / 2);
    for (var i = 0; i < n * n; i++) {
      final at = origin + Offset(i % n * cs, i ~/ n * cs);
      cell(i, (at & Size.square(cs)).deflate(cs * 0.06));
    }
  }

  void _glyph(Canvas canvas, String text, Offset center, double size) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: const Color(0xFFEDEDEF),
          fontSize: size,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, center - painter.size.center(Offset.zero));
    painter.dispose();
  }

  /// Un Taquin presque rangé, en chiffres ou en dégradé.
  void _slide(Canvas canvas, Size size) {
    const order = [1, 2, 3, 4, 0, 5, 7, 8, 6];
    _tiles(size, 3, (i, rect) {
      final tile = order[i];
      if (tile == 0) return;
      final r = RRect.fromRectAndRadius(rect, Radius.circular(rect.width / 5));
      if (variant == 'colors') {
        final x = (tile - 1) % 3 / 2, y = (tile - 1) ~/ 3 / 2;
        final top = Color.lerp(
          const Color(0xFFE5B1AE),
          const Color(0xFFE8D69C),
          x,
        );
        final bottom = Color.lerp(
          const Color(0xFFA2D1CF),
          const Color(0xFFC2B5DC),
          x,
        );
        canvas.drawRRect(r, Paint()..color = Color.lerp(top, bottom, y)!);
      } else {
        canvas.drawRRect(r, Paint()..color = const Color(0xFF2E2E35));
        _glyph(canvas, '$tile', rect.center, rect.height * 0.5);
      }
    });
  }

  /// Soleils et lunes, avec les signes « = » et « × » dans la variante.
  void _binary(Canvas canvas, Size size) {
    const cells = [1, 0, 2, 0, 0, 2, 0, 1, 2, 0, 1, 0, 0, 1, 0, 2];
    final centers = <Offset>[];
    var unit = 0.0;
    _tiles(size, 4, (i, rect) {
      centers.add(rect.center);
      unit = rect.width;
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(unit / 5)),
        Paint()..color = const Color(0xFF25252B),
      );
      final radius = unit * 0.28;
      if (cells[i] == 1) {
        canvas.drawCircle(
          rect.center,
          radius,
          Paint()..color = ZenColors.amber,
        );
      } else if (cells[i] == 2) {
        canvas.drawPath(
          Path.combine(
            PathOperation.difference,
            Path()
              ..addOval(Rect.fromCircle(center: rect.center, radius: radius)),
            Path()..addOval(
              Rect.fromCircle(
                center: rect.center + Offset(radius * 0.6, -radius * 0.4),
                radius: radius * 0.85,
              ),
            ),
          ),
          Paint()..color = const Color(0xFF9FB4E8),
        );
      }
    });
    if (variant != 'signs') return;
    for (final (a, b, sign) in const [
      (0, 1, '×'),
      (5, 6, '='),
      (6, 10, '×'),
      (8, 12, '='),
    ]) {
      final at = Offset.lerp(centers[a], centers[b], 0.5)!;
      canvas.drawCircle(
        at,
        unit * 0.24,
        Paint()..color = const Color(0xFF141417),
      );
      _glyph(canvas, sign, at, unit * 0.42);
    }
  }

  void _sudoku(Canvas canvas, Size size) {
    final n = variant.endsWith('6') ? 6 : 9;
    final side = size.shortestSide * 0.74;
    final rect = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: side,
      height: side,
    );
    final cs = side / n;
    final thin = Paint()
      ..color = const Color(0xFF34343B)
      ..strokeWidth = 1;
    for (var i = 1; i < n; i++) {
      canvas.drawLine(
        Offset(rect.left + i * cs, rect.top),
        Offset(rect.left + i * cs, rect.bottom),
        thin,
      );
      canvas.drawLine(
        Offset(rect.left, rect.top + i * cs),
        Offset(rect.right, rect.top + i * cs),
        thin,
      );
    }
    final thick = Paint()
      ..color = ZenColors.sand
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    if (variant.startsWith('jigsaw')) {
      // Quelques frontières de zones irrégulières.
      final p = Path()
        ..moveTo(rect.left, rect.top + 2 * cs)
        ..relativeLineTo(cs * 2, 0)
        ..relativeLineTo(0, cs)
        ..relativeLineTo(cs * 2, 0)
        ..relativeLineTo(0, -cs * 2)
        ..relativeLineTo(cs, 0)
        ..relativeLineTo(0, -cs)
        ..moveTo(rect.left + cs * 3, rect.bottom)
        ..relativeLineTo(0, -cs * 2)
        ..relativeLineTo(cs * 2, 0)
        ..relativeLineTo(0, -cs)
        ..lineTo(rect.right, rect.top + cs * (n - 3));
      canvas.drawPath(p, thick);
    } else {
      final bw = n == 9 ? 3 : 3, bh = n == 9 ? 3 : 2;
      for (var i = bw; i < n; i += bw) {
        canvas.drawLine(
          Offset(rect.left + i * cs, rect.top),
          Offset(rect.left + i * cs, rect.bottom),
          thick,
        );
      }
      for (var i = bh; i < n; i += bh) {
        canvas.drawLine(
          Offset(rect.left, rect.top + i * cs),
          Offset(rect.right, rect.top + i * cs),
          thick,
        );
      }
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(4)),
      thick..color = ZenColors.sand,
    );
    if (variant == 'x9') {
      final diag = Paint()
        ..color = ZenColors.amber.withValues(alpha: 0.8)
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(rect.topLeft, rect.bottomRight, diag);
      canvas.drawLine(rect.topRight, rect.bottomLeft, diag);
    }
    if (variant == 'knight9') {
      final a = rect.topLeft + Offset(cs * 2.5, cs * 3.5);
      final b = a + Offset(cs * 2, cs);
      final c = a + Offset(cs, -cs * 2);
      final dot = Paint()..color = ZenColors.amber;
      final link = Paint()
        ..color = ZenColors.amber.withValues(alpha: 0.6)
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke;
      canvas.drawPath(
        Path()
          ..moveTo(b.dx, b.dy)
          ..lineTo(a.dx, a.dy)
          ..lineTo(c.dx, c.dy),
        link,
      );
      for (final o in [a, b, c]) {
        canvas.drawCircle(o, cs * 0.28, dot);
      }
    }
  }

  @override
  bool shouldRepaint(_VariantPainter old) =>
      old.kind != kind || old.variant != variant;
}
