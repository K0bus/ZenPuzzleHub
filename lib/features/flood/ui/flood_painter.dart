import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Palette douce mais bien distincte (aussi par la luminosité).
const floodColors = [
  Color(0xFFE57B7B), // corail
  Color(0xFFF2B84B), // ambre
  Color(0xFF3FAE7A), // jade
  Color(0xFF6C9BD2), // bleu
  Color(0xFFB98BD6), // violet
  Color(0xFFEFE6D0), // crème
];

const floodNames = ['corail', 'ambre', 'jade', 'bleu', 'violet', 'crème'];

/// Durées de l'animation (secondes).
const floodWaveSpan = 0.34;
const floodFade = 0.16;
const floodWinStart = 0.6;
const floodWinSeconds = 1.3;

/// Forme dessinée sur une couleur pour les daltoniens.
void paintFloodShape(Canvas canvas, int color, Offset c, double r, Paint p) {
  switch (color % 6) {
    case 0:
      canvas.drawCircle(c, r, p);
    case 1:
      canvas.drawRect(
        Rect.fromCenter(center: c, width: r * 1.6, height: r * 1.6),
        p,
      );
    case 2:
      canvas.drawPath(
        Path()
          ..moveTo(c.dx, c.dy - r)
          ..lineTo(c.dx + r, c.dy + r * 0.8)
          ..lineTo(c.dx - r, c.dy + r * 0.8)
          ..close(),
        p,
      );
    case 3:
      canvas.drawPath(
        Path()
          ..moveTo(c.dx, c.dy - r * 1.1)
          ..lineTo(c.dx + r * 1.1, c.dy)
          ..lineTo(c.dx, c.dy + r * 1.1)
          ..lineTo(c.dx - r * 1.1, c.dy)
          ..close(),
        p,
      );
    case 4:
      final w = r * 0.5;
      canvas.drawPath(
        Path()
          ..addRect(Rect.fromCenter(center: c, width: r * 2, height: w))
          ..addRect(Rect.fromCenter(center: c, width: w, height: r * 2)),
        p,
      );
    default:
      canvas.drawCircle(
        c,
        r * 0.85,
        Paint()
          ..color = p.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.4,
      );
  }
}

class FloodBoardPainter extends CustomPainter {
  FloodBoardPainter({
    required this.size,
    required this.cells,
    required this.previous,
    required this.wave,
    required this.time,
    required this.won,
    required this.shapes,
    required this.region,
    required this.anchor,
    required Listenable repaint,
  }) : super(repaint: repaint);

  final int size;
  final List<int> cells;
  final List<int>? previous;
  final List<int>? wave;

  /// Secondes écoulées depuis le dernier changement de la grille.
  final double Function() time;
  final bool won;
  final bool shapes;

  /// Cases de la zone du coin (contour) et couleur du repère d'angle.
  final Set<int> region;
  final Color anchor;

  static double _ease(double x) {
    final t = x.clamp(0.0, 1.0);
    return t * t * (3 - 2 * t);
  }

  @override
  void paint(Canvas canvas, Size box) {
    final cs = box.width / size;
    final t = time();
    final w = wave;
    final prev = previous;
    final maxDist = w == null ? 0 : w.fold<int>(0, math.max);
    final step = maxDist == 0 ? 0.0 : floodWaveSpan / maxDist;
    final ink = Paint()..color = const Color(0x8C1C1C21);
    final fill = Paint();
    for (var i = 0; i < cells.length; i++) {
      final r = i ~/ size, c = i % size;
      var color = floodColors[cells[i]];
      if (prev != null && prev[i] != cells[i]) {
        final delay = w == null || w[i] < 0 ? 0.0 : w[i] * step;
        color = Color.lerp(
          floodColors[prev[i]],
          color,
          _ease((t - delay) / floodFade),
        )!;
      }
      var gap = cs * 0.07;
      if (won) {
        gap *= 1 - _ease((t - floodWinStart - (r + c) * 0.035) / 0.5);
      }
      final rect = Rect.fromLTWH(c * cs, r * cs, cs, cs).deflate(gap);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          rect,
          Radius.circular(
            cs * 0.2 * (gap / (cs * 0.07 + 1e-9)).clamp(0.0, 1.0),
          ),
        ),
        fill..color = color,
      );
      if (shapes && gap > 0.2) {
        paintFloodShape(canvas, cells[i], rect.center, cs * 0.18, ink);
      }
    }
    if (!won) _paintAnchor(canvas, cs);
  }

  bool _outside(int r, int c) {
    if (r < 0 || c < 0 || r >= size || c >= size) return true;
    return !region.contains(r * size + c);
  }

  /// Contour de la zone qui absorbe les couleurs + repère sur son angle.
  void _paintAnchor(Canvas canvas, double cs) {
    final edge = Path();
    for (final i in region) {
      final r = i ~/ size, c = i % size;
      final x = c * cs, y = r * cs;
      if (_outside(r - 1, c)) {
        edge.moveTo(x, y);
        edge.lineTo(x + cs, y);
      }
      if (_outside(r + 1, c)) {
        edge.moveTo(x, y + cs);
        edge.lineTo(x + cs, y + cs);
      }
      if (_outside(r, c - 1)) {
        edge.moveTo(x, y);
        edge.lineTo(x, y + cs);
      }
      if (_outside(r, c + 1)) {
        edge.moveTo(x + cs, y);
        edge.lineTo(x + cs, y + cs);
      }
    }
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = cs * 0.07
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(edge, line..color = anchor.withValues(alpha: 0.85));
    // Repère du coin : anneau clair cerclé de sombre, lisible sur toute teinte.
    final c0 = Offset(cs / 2, cs / 2);
    canvas.drawCircle(
      c0,
      cs * 0.2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = cs * 0.13
        ..color = const Color(0xFF1C1C21).withValues(alpha: 0.55),
    );
    canvas.drawCircle(
      c0,
      cs * 0.2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = cs * 0.07
        ..color = anchor,
    );
  }

  @override
  bool shouldRepaint(FloodBoardPainter old) => true;
}
