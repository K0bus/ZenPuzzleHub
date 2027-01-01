import 'package:material_ui/material_ui.dart';

/// Cache des `TextPainter` des nombres d'un plateau peint : un par (texte,
/// taille, couleur), donc renouvelé de lui-même quand le thème ou la taille
/// change. À libérer avec [dispose].
class NumberLabels {
  NumberLabels({this.height});

  /// Hauteur de ligne du texte (`null` : celle de la police).
  final double? height;

  final Map<(String, double, int), TextPainter> _cache = {};

  TextPainter get(String s, double size, Color color) {
    final key = (s, size, color.toARGB32());
    final hit = _cache[key];
    if (hit != null) return hit;
    if (_cache.length > 200) dispose();
    return _cache[key] = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          color: color,
          fontSize: size,
          fontWeight: FontWeight.w700,
          height: height,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
  }

  void dispose() {
    for (final tp in _cache.values) {
      tp.dispose();
    }
    _cache.clear();
  }
}
