import 'dart:math' as math;

import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../engine/colorsort_engine.dart';
import '../state/colorsort_controller.dart';
import 'colorsort_effects.dart';

/// Couleurs distinctes, douces et plates (jusqu'à 10 liquides).
const colorSortPalette = [
  Color(0xFFE5645F), // corail
  Color(0xFFF2A65A), // orange
  Color(0xFFF2D15C), // jaune
  Color(0xFF8ED081), // vert clair
  Color(0xFF1F8A5B), // jade
  Color(0xFF4FB3BF), // turquoise
  Color(0xFF5B8DEF), // bleu
  Color(0xFF8E7CE0), // violet
  Color(0xFFE07BB8), // rose
  Color(0xFFA67C52), // brun
];

/// Noms lus par le lecteur d'écran, dans l'ordre de [colorSortPalette].
const colorSortNames = [
  'corail',
  'orange',
  'jaune',
  'vert clair',
  'jade',
  'turquoise',
  'bleu',
  'violet',
  'rose',
  'brun',
];

/// Libellé du tube [i] : « Tube 3, sommet bleu, 2 sur 4 ».
String tubeLabel(List<int> tube, int i, int cap) {
  if (tube.isEmpty) return 'Tube ${i + 1}, vide';
  final name = colorSortNames[tube.last % colorSortNames.length];
  return ColorSortEngine.isDone(tube, cap)
      ? 'Tube ${i + 1}, terminé, $name'
      : 'Tube ${i + 1}, sommet $name, ${tube.length} sur $cap';
}

/// Disposition des tubes dans la zone de jeu.
class SortLayout {
  SortLayout(Size size, this.n, this.cap) {
    var best = -1.0, bestRows = 1, bestCols = n;
    for (var r = 1; r <= math.min(3, n); r++) {
      final c = (n / r).ceil();
      final w = math.min(
        math.min(size.width / c * 0.66, size.height / r / (cap * 0.78 + 1.0)),
        size.shortestSide * 0.2,
      );
      if (w > best + 0.01) {
        best = w;
        bestRows = r;
        bestCols = c;
      }
    }
    rows = bestRows;
    cols = bestCols;
    w = best;
    unit = w * 0.78;
    rim = w * 0.07;
    height = cap * unit + w * 0.2 + rim;
    cellW = size.width / cols;
    cellH = size.height / rows;
    block = height + w * 0.5;
  }

  final int n, cap;
  late final int rows, cols;
  late final double w, unit, rim, height, cellW, cellH, block;

  Offset _origin(int i) {
    final row = i ~/ cols;
    final inRow = math.min(cols, n - row * cols);
    final col = i - row * cols;
    final x = cellW * (col + (cols - inRow) / 2 + 0.5);
    final blockTop = row * cellH + (cellH - block) / 2;
    return Offset(x, blockTop + w * 0.5);
  }

  /// Centre-haut du tube [i] au repos.
  Offset top(int i) => _origin(i);
  double bottom(int i) => _origin(i).dy + height;

  Rect hit(int i) {
    final o = _origin(i);
    return Rect.fromLTWH(o.dx - cellW / 2, o.dy - w * 0.5, cellW, block);
  }

  int? tubeAt(Offset p) {
    for (var i = 0; i < n; i++) {
      if (hit(i).contains(p)) return i;
    }
    return null;
  }
}

class ColorSortPainter extends CustomPainter {
  ColorSortPainter({
    required this.c,
    required this.fx,
    required this.scheme,
    required this.shapes,
  }) : super(repaint: Listenable.merge([c, fx.clock]));

  final ColorSortController c;
  final ColorSortEffects fx;
  final ColorScheme scheme;
  final bool shapes;

  List<List<int>> get tubes => c.tubes;
  int get capacity => c.capacity;
  int? get selected => c.selected;
  List<int> get hint => c.hint?.cells ?? const [];

  /// Versement en cours et son avancement, lus à chaque image.
  PourVisual? get pour => fx.pour;
  double get pourT => fx.pourT;
  double get winT => fx.winT;

  bool _done(List<int> t) =>
      t.length == capacity && t.every((c) => c == t.first);

  @override
  void paint(Canvas canvas, Size size) {
    final tubes = this.tubes, hint = this.hint;
    final pour = fx.pour, winT = fx.winT, pourT = fx.pourT;
    final n = tubes.length;
    if (n == 0 || !size.width.isFinite || !size.height.isFinite) return;
    if (size.width < 8 || size.height < 8) return;
    final lay = SortLayout(size, n, capacity);
    final w = lay.w;
    if (!w.isFinite || w < 2) return;
    // Progression adoucie : le niveau monte et descend sans à-coup.
    final t = pourT.isFinite ? pourT.clamp(0.0, 1.0) : 1.0;
    final eased = Curves.easeInOutSine.transform(t);
    final tubeRRect = BorderRadius.vertical(
      top: Radius.circular(w * 0.1),
      bottom: Radius.circular(w * 0.5),
    );
    final outline = scheme.onSurfaceVariant.withValues(alpha: 0.55);
    final empty = scheme.surfaceContainerHighest.withValues(alpha: 0.4);
    final fill = Paint();
    final offsets = <double>[];
    final liquidTop = <double>[];

    for (var i = 0; i < n; i++) {
      final tube = tubes[i];
      final lift = fx.lift(i);
      var dy = -lift * w * 0.45;
      if (winT > 0 && winT < 1 && tube.isNotEmpty) {
        final k = ((winT * 1.7) - i * 0.07).clamp(0.0, 1.0);
        dy -= math.sin(k * math.pi) * w * 0.12;
      }
      offsets.add(dy);
      final o = lay.top(i);
      final rect = Rect.fromLTWH(o.dx - w / 2, o.dy + dy, w, lay.height);
      final shape = tubeRRect.toRRect(rect);
      canvas.drawRRect(shape, fill..color = empty);

      // Couches : celles qui partent ou arrivent sont partielles.
      final segs = <(int, double)>[for (final c in tube) (c, 1.0)];
      final p = pour;
      if (p != null && t < 1) {
        if (i == p.src) segs.add((p.color, (1 - eased) * p.count));
        if (i == p.dst) {
          for (var k = 0; k < p.count && k < segs.length; k++) {
            final idx = segs.length - 1 - k;
            segs[idx] = (segs[idx].$1, eased);
          }
        }
      }
      // Regroupe les couches voisines de même couleur (aucune couture).
      final merged = <(int, double)>[];
      for (final s in segs) {
        if (merged.isNotEmpty && merged.last.$1 == s.$1) {
          merged[merged.length - 1] = (s.$1, merged.last.$2 + s.$2);
        } else {
          merged.add(s);
        }
      }
      final inner = RRect.fromRectAndCorners(
        Rect.fromLTWH(
          rect.left + lay.rim,
          rect.top + lay.rim,
          w - 2 * lay.rim,
          lay.height - 2 * lay.rim,
        ),
        topLeft: Radius.circular(w * 0.05),
        topRight: Radius.circular(w * 0.05),
        bottomLeft: Radius.circular(w * 0.5 - lay.rim),
        bottomRight: Radius.circular(w * 0.5 - lay.rim),
      );
      canvas.save();
      canvas.clipRRect(inner);
      var y = inner.bottom;
      for (final (c, amount) in merged) {
        final h = amount * lay.unit;
        canvas.drawRect(
          Rect.fromLTRB(inner.left, y - h - 0.5, inner.right, y),
          fill..color = colorSortPalette[c % colorSortPalette.length],
        );
        y -= h;
      }
      liquidTop.add(y);
      if (shapes) {
        var base = inner.bottom;
        for (final (c, amount) in segs) {
          final center = Offset(o.dx, base - amount * lay.unit / 2);
          if (amount > 0.05) _glyph(canvas, c, center, lay.unit * 0.2 * amount);
          base -= amount * lay.unit;
        }
      }
      canvas.restore();

      // Contour : sélection, indice, tube terminé.
      final done = _done(tube);
      var stroke = outline;
      var width = lay.rim;
      if (done) {
        final tint = colorSortPalette[tube.first % colorSortPalette.length];
        stroke = Color.lerp(
          tint,
          ZenColors.jade,
          winT * 0.6,
        )!.withValues(alpha: 0.9);
      }
      if (hint.contains(i)) {
        stroke = hint.first == i ? ZenColors.amber : ZenColors.jade;
        width = lay.rim * 1.8;
      }
      if (c.selected == i) {
        stroke = scheme.onSurface;
        width = lay.rim * 1.6;
      }
      canvas.drawRRect(
        shape.deflate(width / 2),
        Paint()
          ..color = stroke
          ..style = PaintingStyle.stroke
          ..strokeWidth = width,
      );
    }

    // Filet de liquide qui passe d'un tube à l'autre.
    final p = pour;
    if (p != null && t > 0 && t < 1 && p.src < n && p.dst < n) {
      final env = math.min(1.0, math.min(t / 0.15, (1 - t) / 0.15));
      final from = lay.top(p.src);
      final to = lay.top(p.dst);
      final dir = to.dx == from.dx ? 0.0 : (to.dx > from.dx ? 1.0 : -1.0);
      final sx = from.dx + dir * w * 0.3;
      final sy = from.dy + offsets[p.src];
      final level =
          (tubes[p.dst].length - p.count + p.count * eased) * lay.unit;
      final ey = lay.bottom(p.dst) + offsets[p.dst] - lay.rim - level;
      final ex = to.dx;
      final path = Path()
        ..moveTo(sx, sy)
        ..quadraticBezierTo(ex, sy - w * 0.05, ex, math.max(ey, sy + 1));
      canvas.drawPath(
        path,
        Paint()
          ..color = colorSortPalette[p.color % colorSortPalette.length]
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.2 * env
          ..strokeCap = StrokeCap.butt,
      );
    }
  }

  /// Un bouton par tube pour le lecteur d'écran.
  @override
  SemanticsBuilderCallback get semanticsBuilder => (size) {
    if (tubes.isEmpty || size.width < 8 || size.height < 8) return const [];
    final lay = SortLayout(size, tubes.length, capacity);
    return [
      for (var i = 0; i < tubes.length; i++)
        CustomPainterSemantics(
          rect: lay.hit(i),
          properties: SemanticsProperties(
            label: tubeLabel(tubes[i], i, capacity),
            button: true,
            selected: selected == i,
            textDirection: TextDirection.ltr,
            onTap: () => fx.tap(i),
          ),
        ),
    ];
  };

  /// Petite forme sombre, propre à chaque couleur (pour les daltoniens).
  void _glyph(Canvas canvas, int color, Offset c, double r) {
    final paint = Paint()..color = Colors.black.withValues(alpha: 0.32);
    final line = Paint()
      ..color = paint.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.5
      ..strokeCap = StrokeCap.round;
    switch (color % 10) {
      case 0:
        canvas.drawCircle(c, r, paint);
      case 1:
        canvas.drawRect(
          Rect.fromCenter(center: c, width: r * 1.8, height: r * 1.8),
          paint,
        );
      case 2:
        canvas.drawPath(
          Path()
            ..moveTo(c.dx, c.dy - r * 1.1)
            ..lineTo(c.dx + r * 1.1, c.dy + r * 0.8)
            ..lineTo(c.dx - r * 1.1, c.dy + r * 0.8)
            ..close(),
          paint,
        );
      case 3:
        canvas.drawPath(
          Path()
            ..moveTo(c.dx, c.dy - r * 1.2)
            ..lineTo(c.dx + r * 1.2, c.dy)
            ..lineTo(c.dx, c.dy + r * 1.2)
            ..lineTo(c.dx - r * 1.2, c.dy)
            ..close(),
          paint,
        );
      case 4:
        canvas.drawLine(c.translate(-r, 0), c.translate(r, 0), line);
        canvas.drawLine(c.translate(0, -r), c.translate(0, r), line);
      case 5:
        canvas.drawCircle(c, r * 0.85, line);
      case 6:
        final path = Path();
        for (var k = 0; k < 6; k++) {
          final a = math.pi / 3 * k - math.pi / 2;
          final pt = c + Offset(math.cos(a), math.sin(a)) * r * 1.15;
          k == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
        }
        canvas.drawPath(path..close(), paint);
      case 7:
        canvas.drawLine(
          c.translate(-r * 1.2, 0),
          c.translate(r * 1.2, 0),
          line,
        );
      case 8:
        canvas.drawLine(c.translate(-r, -r), c.translate(r, r), line);
        canvas.drawLine(c.translate(-r, r), c.translate(r, -r), line);
      default:
        final path = Path();
        for (var k = 0; k < 10; k++) {
          final a = math.pi / 5 * k - math.pi / 2;
          final rr = k.isEven ? r * 1.25 : r * 0.55;
          final pt = c + Offset(math.cos(a), math.sin(a)) * rr;
          k == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
        }
        canvas.drawPath(path..close(), paint);
    }
  }

  @override
  bool shouldRepaint(ColorSortPainter old) => true;
}
