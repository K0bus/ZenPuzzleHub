import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../engine/pipes_engine.dart';
import '../state/pipes_flow.dart';

/// Durée de la célébration (vague puis éclat), à garder sous le `winDelay`.
const pipesWinSeconds = 2.4;

/// Dessine tout le plateau en un seul passage : tuiles, tuyaux, liquide
/// ondulant, étapes, source, arrivée et célébration de victoire.
class PipesBoardPainter extends CustomPainter {
  PipesBoardPainter({
    required this.size,
    required this.masks,
    required this.flow,
    required this.checkpoints,
    required this.hinted,
    required this.sourceRow,
    required this.sinkRow,
    required this.turnStart,
    required this.time,
    required this.winTime,
    required this.scheme,
    Listenable? repaint,
  }) : super(repaint: repaint);

  final int size;
  final List<int> masks;
  final PipesFlowModel flow;
  final Set<int> checkpoints;
  final Set<int> hinted;
  final int sourceRow;
  final int sinkRow;

  /// Instant du dernier quart de tour de chaque tuile.
  final List<double> turnStart;

  /// Horloge de l'animation, en secondes (lue au moment de peindre).
  final double Function() time;

  /// Instant de la victoire (en secondes), ou `null`.
  final double? Function() winTime;
  final ColorScheme scheme;

  static const _ink = Color(0xFF141417);
  static final _foam = Color.lerp(ZenColors.jade, Colors.white, 0.45)!;

  @override
  void paint(Canvas canvas, Size box) {
    final n = size;
    final cs = box.width / (n + 1);
    final half = cs / 2;
    final t = time();
    final w0 = winTime();
    final wt = w0 == null ? null : t - w0;
    // Front de la vague : colonne atteinte, du bord gauche au bord droit.
    final front = wt == null ? -9.0 : (wt - 0.25) / 1.1 * (n + 1.5) - 0.5;

    _drawStub(canvas, cs, t, source: true, wt: wt);
    _drawStub(canvas, cs, t, source: false, wt: wt);

    for (var i = 0; i < n * n; i++) {
      final col = i % n, row = i ~/ n;
      final swell = wt == null ? 0.0 : (front - col).clamp(0.0, 1.0);
      canvas.save();
      canvas.translate(half + col * cs, row * cs);
      _drawTile(canvas, cs, i, t, swell);
      canvas.restore();
    }
    if (wt != null) _drawBurst(canvas, box, cs, wt);
  }

  void _drawTile(Canvas canvas, double cs, int i, double t, double swell) {
    final inner = cs * 0.93;
    final gap = (cs - inner) / 2;
    final rect = Rect.fromLTWH(gap, gap, inner, inner);
    final rr = RRect.fromRectAndRadius(rect, Radius.circular(cs * 0.2));
    final lvl = math.max(flow.level[i], swell);
    final bg = hinted.contains(i)
        ? ZenColors.amber.withValues(alpha: 0.3)
        : Color.lerp(
            scheme.surfaceContainerHigh,
            ZenColors.jade.withValues(alpha: 0.12),
            math.min(1.0, math.max(flow.level[i], swell * 0.9)),
          )!;
    canvas.drawRRect(rr, Paint()..color = bg);

    final mask = masks[i];
    final center = Offset(cs / 2, cs / 2);
    canvas.save();
    // Quart de tour animé : le tuyau arrive depuis 90° en arrière.
    final k = ((t - turnStart[i]) / 0.16).clamp(0.0, 1.0);
    final residual = -math.pi / 2 * (1 - Curves.easeOut.transform(k));
    if (residual != 0) {
      canvas.translate(center.dx, center.dy);
      canvas.rotate(residual);
      canvas.translate(-center.dx, -center.dy);
    }
    final arms = [
      for (final d in Dir.all)
        if (mask & d != 0) d,
    ];
    final wall = cs * 0.30, channel = cs * 0.21, liquid = cs * 0.17;
    final bump = 1 + 0.35 * math.sin(math.pi * swell);
    final endsOf = {
      Dir.n: Offset(cs / 2, 0),
      Dir.e: Offset(cs, cs / 2),
      Dir.s: Offset(cs / 2, cs),
      Dir.w: Offset(0, cs / 2),
    };
    final lone = arms.length == 1;
    void tube(double width, Color color) {
      final p = Paint()
        ..color = color
        ..strokeWidth = width
        ..strokeCap = StrokeCap.butt;
      for (final d in arms) {
        canvas.drawLine(center, endsOf[d]!, p);
      }
      canvas.drawCircle(center, width / 2, p);
      if (lone) canvas.drawCircle(center, width * 0.95, p);
    }

    tube(wall, flow.level[i] > 0 ? ZenColors.jadeDark : scheme.outline);
    tube(channel, _ink.withValues(alpha: 0.85));

    if (lvl > 0.001 && arms.isNotEmpty) {
      var entry = flow.entry[i];
      if (mask & entry == 0) entry = arms.first;
      final seed = i * 0.83;
      // Bras d'entrée, du bord vers le centre ; puis les autres, du centre.
      final inFill = (lvl * 2).clamp(0.0, 1.0);
      final outFill = (lvl * 2 - 1).clamp(0.0, 1.0);
      final paths = <Path>[
        _wave(endsOf[entry]!, center, inFill, t, seed, liquid),
        if (outFill > 0)
          for (final d in arms)
            if (d != entry)
              _wave(center, endsOf[d]!, outFill, t, seed + d, liquid),
      ];
      final body = Paint()
        ..color = ZenColors.jade
        ..style = PaintingStyle.stroke
        ..strokeWidth = liquid * bump
        ..strokeCap = StrokeCap.butt
        ..strokeJoin = StrokeJoin.round;
      final shine = Paint()
        ..color = _foam.withValues(alpha: 0.45 + 0.2 * math.sin(t * 2.4 + seed))
        ..style = PaintingStyle.stroke
        ..strokeWidth = liquid * 0.32
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      for (final p in paths) {
        canvas.drawPath(p, body);
      }
      if (lvl > 0.45) {
        canvas.drawCircle(
          center,
          liquid * bump / 2,
          Paint()..color = ZenColors.jade,
        );
      }
      for (final p in paths) {
        canvas.drawPath(p.shift(Offset(0, -liquid * 0.14)), shine);
      }
    }
    canvas.restore();

    if (checkpoints.contains(i)) {
      final done = lvl > 0.5;
      canvas.drawCircle(
        center,
        cs * 0.21,
        Paint()..color = scheme.surfaceContainerHighest,
      );
      canvas.drawCircle(
        center,
        cs * 0.21,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = cs * 0.05
          ..color = done ? _foam : scheme.surfaceContainerLowest,
      );
      canvas.drawCircle(
        center,
        cs * 0.09,
        Paint()..color = done ? ZenColors.jade : const Color(0xFFEDEDEF),
      );
    }
  }

  /// Segment de [a] vers [b], rempli sur la fraction [part], avec une
  /// ondulation latérale douce (nulle aux extrémités pour rester raccordée).
  Path _wave(
    Offset a,
    Offset b,
    double part,
    double t,
    double seed,
    double width,
  ) {
    final end = Offset.lerp(a, b, part)!;
    final dir = b - a;
    final len = dir.distance;
    final normal = Offset(-dir.dy / len, dir.dx / len);
    final path = Path()..moveTo(a.dx, a.dy);
    const steps = 6;
    for (var s = 1; s <= steps; s++) {
      final u = s / steps * part;
      final off = math.sin(t * 2.2 + seed + u * 5.0) *
          width *
          0.11 *
          math.sin(math.pi * u);
      final p = Offset.lerp(a, end, s / steps)!;
      path.lineTo(p.dx + normal.dx * off, p.dy + normal.dy * off);
    }
    return path;
  }

  /// Tuyau d'amenée (source) ou de sortie (arrivée), dans la demi-colonne.
  void _drawStub(
    Canvas canvas,
    double cs,
    double t, {
    required bool source,
    required double? wt,
  }) {
    final half = cs / 2;
    final n = size;
    final row = source ? sourceRow : sinkRow;
    final cy = row * cs + half;
    final x0 = source ? 0.0 : half + n * cs;
    var done = source ? 1.0 : flow.sinkLevel;
    if (wt != null && wt > 1.2) done = 1.0;
    final wallW = cs * 0.30, channelW = cs * 0.21, liquidW = cs * 0.17;
    // Tronçon horizontal, l'eau y va toujours de gauche à droite.
    final a = Offset(source ? x0 + half * 0.45 : x0, cy);
    final b = Offset(source ? x0 + half : x0 + half * 0.55, cy);
    canvas.drawLine(
      a,
      b,
      Paint()
        ..strokeWidth = wallW
        ..color = done > 0 ? ZenColors.jadeDark : scheme.outline,
    );
    canvas.drawLine(
      a,
      b,
      Paint()
        ..strokeWidth = channelW
        ..color = _ink,
    );
    if (done > 0) {
      canvas.drawPath(
        _wave(a, b, done, t, source ? 0.3 : 1.7, liquidW),
        Paint()
          ..color = ZenColors.jade
          ..style = PaintingStyle.stroke
          ..strokeWidth = liquidW,
      );
    }
    if (source) {
      final o = Offset(x0 + half * 0.45, cy);
      final r = math.min(half, cs) * 0.72;
      canvas.drawCircle(o, r, Paint()..color = ZenColors.jade);
      canvas.drawCircle(o, r * 0.45, Paint()..color = _ink);
      // Un léger souffle autour de la source.
      canvas.drawCircle(
        o,
        r * (1.15 + 0.08 * math.sin(t * 1.6)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = cs * 0.025
          ..color = ZenColors.jade.withValues(alpha: 0.25),
      );
    } else {
      final o = Offset(x0 + half * 0.55, cy);
      final d = math.min(half, cs) * 0.72 * 1.1;
      final diamond = Path()
        ..moveTo(o.dx, o.dy - d)
        ..lineTo(o.dx + d, o.dy)
        ..lineTo(o.dx, o.dy + d)
        ..lineTo(o.dx - d, o.dy)
        ..close();
      canvas.drawPath(
        diamond,
        Paint()
          ..color = Color.lerp(ZenColors.amber, ZenColors.jade, done)!,
      );
      canvas.drawPath(
        diamond,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = d * 0.16
          ..strokeJoin = StrokeJoin.round
          ..color = _ink,
      );
    }
  }

  /// Éclat zen : deux ondes calmes qui partent de l'arrivée.
  void _drawBurst(Canvas canvas, Size box, double cs, double wt) {
    const start = 1.35;
    if (wt < start) return;
    final o = Offset(cs / 2 + size * cs, sinkRow * cs + cs / 2);
    final reach = box.longestSide * 0.95;
    for (var k = 0; k < 2; k++) {
      final p = ((wt - start - k * 0.28) / 1.0).clamp(0.0, 1.0);
      if (p <= 0 || p >= 1) continue;
      final e = Curves.easeOutCubic.transform(p);
      canvas.drawCircle(
        o,
        reach * e,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = cs * (0.16 - 0.1 * p)
          ..color = (k == 0 ? _foam : ZenColors.sand).withValues(
            alpha: 0.55 * (1 - p),
          ),
      );
    }
    final glow = (1 - ((wt - start) / 1.0).clamp(0.0, 1.0));
    canvas.drawCircle(
      o,
      cs * (0.6 + 1.2 * (1 - glow)),
      Paint()..color = ZenColors.jade.withValues(alpha: 0.28 * glow),
    );
  }

  @override
  bool shouldRepaint(PipesBoardPainter old) => true;
}
