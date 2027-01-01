import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';

enum Glyph { tree, tent, grass }

/// Formes simples et plates : un arbre rond sur son tronc, une tente
/// triangulaire, trois brins d'herbe.
class GlyphPainter extends CustomPainter {
  const GlyphPainter(this.glyph, {this.color});

  final Glyph glyph;
  final Color? color;

  @override
  void paint(Canvas canvas, Size size) =>
      paintGlyph(canvas, size, glyph, color: color);

  @override
  bool shouldRepaint(GlyphPainter old) =>
      old.glyph != glyph || old.color != color;
}

/// Dessine [glyph] dans un carré [size] à l'origine du canevas (à translater
/// par l'appelant). Réutilisé par le plateau peint d'un seul tenant.
void paintGlyph(Canvas canvas, Size size, Glyph glyph, {Color? color}) {
  final w = size.width, h = size.height;
  switch (glyph) {
    case Glyph.tree:
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.44, h * 0.55, w * 0.12, h * 0.33),
          Radius.circular(w * 0.04),
        ),
        Paint()..color = const Color(0xFF8A6A4A),
      );
      canvas.drawCircle(
        Offset(w * 0.5, h * 0.4),
        w * 0.3,
        Paint()..color = color ?? const Color(0xFF3F9E6A),
      );
      canvas.drawCircle(
        Offset(w * 0.42, h * 0.34),
        w * 0.09,
        Paint()..color = const Color(0xFF5DBB86),
      );
    case Glyph.tent:
      final c = color ?? ZenColors.amber;
      canvas.drawPath(
        Path()
          ..moveTo(w * 0.5, h * 0.14)
          ..lineTo(w * 0.9, h * 0.84)
          ..lineTo(w * 0.1, h * 0.84)
          ..close(),
        Paint()..color = c,
      );
      canvas.drawPath(
        Path()
          ..moveTo(w * 0.5, h * 0.5)
          ..lineTo(w * 0.62, h * 0.84)
          ..lineTo(w * 0.38, h * 0.84)
          ..close(),
        Paint()..color = const Color(0xFF3B2A0A).withValues(alpha: 0.55),
      );
    case Glyph.grass:
      final p = Paint()
        ..color = color ?? ZenColors.jade.withValues(alpha: 0.6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.09
        ..strokeCap = StrokeCap.round;
      for (final (dx, tip) in [(0.3, 0.3), (0.5, 0.18), (0.7, 0.3)]) {
        canvas.drawPath(
          Path()
            ..moveTo(w * 0.5, h * 0.85)
            ..quadraticBezierTo(
              w * dx,
              h * 0.6,
              w * (dx + (dx - 0.5) * 0.3),
              h * tip,
            ),
          p,
        );
      }
  }
}
