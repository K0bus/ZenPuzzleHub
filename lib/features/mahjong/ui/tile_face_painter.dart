import 'package:material_ui/material_ui.dart';

const _blue = Color(0xFF3D6FB6);
const _red = Color(0xFFC8483F);
const _green = Color(0xFF2E8B57);
const _ink = Color(0xFF2F3A4A);

// Nord, est, sud, ouest.
const _winds = ['北', '東', '南', '西'];

const _numerals = ['一', '二', '三', '四', '五', '六', '七', '八', '九'];

/// Positions (0..1) des motifs pour 1 à 9 éléments.
List<Offset> _layout(int k) {
  switch (k) {
    case 1:
      return const [Offset(0.5, 0.5)];
    case 2:
      return const [Offset(0.5, 0.27), Offset(0.5, 0.73)];
    case 3:
      return const [Offset(0.27, 0.24), Offset(0.5, 0.5), Offset(0.73, 0.76)];
    case 4:
      return const [
        Offset(0.3, 0.28),
        Offset(0.7, 0.28),
        Offset(0.3, 0.72),
        Offset(0.7, 0.72),
      ];
    case 5:
      return const [
        Offset(0.28, 0.24),
        Offset(0.72, 0.24),
        Offset(0.5, 0.5),
        Offset(0.28, 0.76),
        Offset(0.72, 0.76),
      ];
  }
  final rows = (k / 3).ceil();
  final out = <Offset>[];
  var left = k;
  for (var r = 0; r < rows; r++) {
    final inRow = left >= 3 ? (left == 4 ? 2 : 3) : left;
    for (var c = 0; c < inRow; c++) {
      out.add(Offset((c + 1) / (inRow + 1), (r + 0.5) / rows));
    }
    left -= inRow;
  }
  return out;
}

/// Nom de la face [face], pour les lecteurs d'écran.
String tileFaceName(int face) {
  String count(int k, String suit) => '$k $suit${k > 1 ? 's' : ''}';
  return switch (face) {
    < 9 => count(face + 1, 'cercle'),
    < 18 => count(face - 8, 'bambou'),
    < 27 => count(face - 17, 'caractère'),
    27 => 'vent du nord',
    28 => 'vent d’est',
    29 => 'vent du sud',
    30 => 'vent d’ouest',
    31 => 'dragon rouge',
    32 => 'dragon vert',
    _ => 'dragon blanc',
  };
}

/// Dessine la face d'une tuile dans [rect].
void paintTileFace(Canvas canvas, Rect rect, int face) {
  final inner = rect.deflate(rect.width * 0.12);
  if (face < 9) {
    final k = face + 1;
    final radius =
        inner.width *
        (k <= 2
            ? 0.2
            : k <= 5
            ? 0.14
            : 0.11);
    for (final (n, p) in _layout(k).indexed) {
      final center =
          inner.topLeft + Offset(p.dx * inner.width, p.dy * inner.height);
      final color = [_blue, _red, _green][(n + face) % 3];
      canvas.drawCircle(center, radius, Paint()..color = color);
      canvas.drawCircle(center, radius * 0.45, Paint()..color = Colors.white);
    }
  } else if (face < 18) {
    final k = face - 8;
    final positions = _layout(k);
    final w = inner.width * (k <= 3 ? 0.14 : 0.1);
    final h =
        inner.height *
        (k <= 3
            ? 0.36
            : k <= 6
            ? 0.3
            : 0.24);
    for (final (n, p) in positions.indexed) {
      final center =
          inner.topLeft + Offset(p.dx * inner.width, p.dy * inner.height);
      final r = RRect.fromRectAndRadius(
        Rect.fromCenter(center: center, width: w, height: h),
        Radius.circular(w / 2),
      );
      canvas.drawRRect(r, Paint()..color = k == 1 || n.isOdd ? _red : _green);
      canvas.drawLine(
        Offset(center.dx - w / 2, center.dy),
        Offset(center.dx + w / 2, center.dy),
        Paint()
          ..color = Colors.white
          ..strokeWidth = 1,
      );
    }
  } else if (face < 27) {
    // Caractères : numéral chinois au-dessus, 萬 (dix mille) en rouge dessous.
    final half = inner.height / 2;
    _label(
      canvas,
      Rect.fromLTWH(inner.left, inner.top, inner.width, half),
      _numerals[face - 18],
      _ink,
      half * 0.82,
    );
    _label(
      canvas,
      Rect.fromLTWH(inner.left, inner.top + half, inner.width, half),
      '萬',
      _red,
      half * 0.82,
    );
  } else if (face < 31) {
    _label(canvas, inner, _winds[face - 27], _ink, inner.height * 0.6);
  } else {
    // Dragons : 中 rouge, 發 vert, 白 dans le cadre bleu traditionnel.
    switch (face) {
      case 31:
        _label(canvas, inner, '中', _red, inner.height * 0.62);
      case 32:
        _label(canvas, inner, '發', _green, inner.height * 0.56);
      default:
        final frame = Rect.fromCenter(
          center: inner.center,
          width: inner.width * 0.9,
          height: inner.height * 0.88,
        );
        canvas.drawRect(
          frame,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = rect.width * 0.06
            ..color = _blue,
        );
        _label(canvas, frame, '白', _blue, inner.height * 0.42);
    }
  }
}

/// Idéogrammes déjà mis en page : le plateau entier est redessiné à chaque
/// image d'une animation, et la mise en page du texte coûte bien plus cher que
/// son dessin. Un plateau au repos en demande 17 au plus ; les tuiles qui
/// s'effacent changent de taille à chaque image, d'où la limite.
final Map<(String, Color, double), TextPainter> _labels = {};

void _label(Canvas canvas, Rect area, String text, Color color, double size) {
  final key = (text, color, size);
  var tp = _labels[key];
  if (tp == null) {
    if (_labels.length >= 64) {
      for (final old in _labels.values) {
        old.dispose();
      }
      _labels.clear();
    }
    tp = _labels[key] = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontFamily: 'ZenTiles',
          fontSize: size,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
  }
  tp.paint(canvas, area.center - Offset(tp.width / 2, tp.height / 2));
}
