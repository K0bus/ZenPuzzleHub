import 'package:material_ui/material_ui.dart';

import '../progress/game_kind.dart';
import '../theme/app_theme.dart';

/// Vignette dessinée de chaque jeu (aucune image embarquée).
class GameArt extends StatelessWidget {
  const GameArt({super.key, required this.kind, this.size = 72});

  final GameKind kind;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFF141417),
        borderRadius: BorderRadius.circular(size * 0.3),
        border: Border.all(color: scheme.outlineVariant, width: 1.5),
      ),
      child: CustomPaint(painter: _ArtPainter(kind)),
    );
  }
}

class _ArtPainter extends CustomPainter {
  _ArtPainter(this.kind);

  final GameKind kind;

  static const _green = Color(0xFF1F8A5B);

  void _text(
    Canvas canvas,
    String t,
    Offset center,
    double size,
    Color c, {
    FontWeight weight = FontWeight.w700,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: t,
        style: TextStyle(color: c, fontSize: size, fontWeight: weight),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  void _head(Canvas canvas, Offset tip, Offset dir, double s, Color c) {
    final n = Offset(-dir.dy, dir.dx);
    canvas.drawPath(
      Path()
        ..moveTo(tip.dx, tip.dy)
        ..lineTo(
          tip.dx - dir.dx * s + n.dx * s * 0.8,
          tip.dy - dir.dy * s + n.dy * s * 0.8,
        )
        ..lineTo(
          tip.dx - dir.dx * s - n.dx * s * 0.8,
          tip.dy - dir.dy * s - n.dy * s * 0.8,
        )
        ..close(),
      Paint()..color = c,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    Paint line(Color c, double w) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * w
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    switch (kind) {
      case GameKind.arrows:
        // Flèche sable coudée vers le bas, flèche ambre vers le haut.
        canvas.drawPath(
          Path()
            ..moveTo(s * 0.32, s * 0.3)
            ..lineTo(s * 0.68, s * 0.3)
            ..lineTo(s * 0.68, s * 0.56),
          line(ZenColors.cream, 0.09),
        );
        _head(
          canvas,
          Offset(s * 0.68, s * 0.74),
          const Offset(0, 1),
          s * 0.14,
          ZenColors.cream,
        );
        canvas.drawLine(
          Offset(s * 0.4, s * 0.8),
          Offset(s * 0.4, s * 0.55),
          line(ZenColors.amber, 0.09),
        );
        _head(
          canvas,
          Offset(s * 0.4, s * 0.38),
          const Offset(0, -1),
          s * 0.14,
          ZenColors.amber,
        );
      case GameKind.mahjong:
        final back = RRect.fromRectAndRadius(
          Rect.fromLTWH(s * 0.18, s * 0.16, s * 0.4, s * 0.5),
          Radius.circular(s * 0.08),
        );
        canvas.drawRRect(back, Paint()..color = const Color(0xFFBDB6A6));
        final front = Rect.fromLTWH(s * 0.36, s * 0.3, s * 0.42, s * 0.52);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            front.translate(s * 0.02, s * 0.04),
            Radius.circular(s * 0.08),
          ),
          Paint()..color = const Color(0xFF9C9482),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(front, Radius.circular(s * 0.08)),
          Paint()..color = const Color(0xFFF3EEDF),
        );
        for (var i = 0; i < 3; i++) {
          final x = front.left + front.width * (0.3 + i * 0.2);
          canvas.drawLine(
            Offset(x, front.top + front.height * 0.32),
            Offset(x, front.top + front.height * 0.68),
            line(_green, 0.05),
          );
        }
      case GameKind.kings:
        const r = ZenColors.regions;
        const grid = [
          [0, 0, 1],
          [3, 1, 1],
          [3, 2, 2],
        ];
        final cell = s * 0.19, gap = s * 0.03;
        final origin = s * 0.5 - (cell * 3 + gap * 2) / 2;
        for (var y = 0; y < 3; y++) {
          for (var x = 0; x < 3; x++) {
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromLTWH(
                  origin + x * (cell + gap),
                  origin + y * (cell + gap),
                  cell,
                  cell,
                ),
                Radius.circular(s * 0.03),
              ),
              Paint()..color = r[grid[y][x]],
            );
          }
        }
        final c = Offset(s * 0.5, s * 0.5);
        final w = cell * 0.62, h = cell * 0.42;
        canvas.drawPath(
          Path()
            ..moveTo(c.dx - w / 2, c.dy + h / 2)
            ..lineTo(c.dx - w / 2, c.dy - h / 2)
            ..lineTo(c.dx - w / 4, c.dy)
            ..lineTo(c.dx, c.dy - h / 2)
            ..lineTo(c.dx + w / 4, c.dy)
            ..lineTo(c.dx + w / 2, c.dy - h / 2)
            ..lineTo(c.dx + w / 2, c.dy + h / 2)
            ..close(),
          Paint()
            ..color = ZenColors.ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = s * 0.018
            ..strokeJoin = StrokeJoin.round,
        );
      case GameKind.snap:
        final path = Path()
          ..moveTo(s * 0.3, s * 0.3)
          ..lineTo(s * 0.68, s * 0.3)
          ..lineTo(s * 0.68, s * 0.5)
          ..lineTo(s * 0.32, s * 0.5)
          ..lineTo(s * 0.32, s * 0.7)
          ..lineTo(s * 0.7, s * 0.7);
        canvas.drawPath(
          path,
          line(const Color(0xFFF2B48C), 0.13)
            ..shader = const LinearGradient(
              colors: [Color(0xFFF0A3A0), Color(0xFFF4CE84)],
            ).createShader(Offset.zero & size),
        );
        for (final (o, n) in [
          (Offset(s * 0.3, s * 0.3), '1'),
          (Offset(s * 0.5, s * 0.5), '2'),
          (Offset(s * 0.7, s * 0.7), '3'),
        ]) {
          canvas.drawCircle(o, s * 0.055, Paint()..color = Colors.white);
          _text(canvas, n, o, s * 0.07, ZenColors.ink);
        }
      case GameKind.pipes:
        canvas.drawPath(
          Path()
            ..moveTo(s * 0.28, s * 0.32)
            ..lineTo(s * 0.48, s * 0.32)
            ..lineTo(s * 0.48, s * 0.56)
            ..lineTo(s * 0.68, s * 0.56)
            ..lineTo(s * 0.68, s * 0.72),
          line(ZenColors.jade, 0.06),
        );
        canvas.drawCircle(
          Offset(s * 0.26, s * 0.32),
          s * 0.06,
          line(ZenColors.jade, 0.045),
        );
        canvas.drawCircle(
          Offset(s * 0.68, s * 0.74),
          s * 0.07,
          Paint()..color = ZenColors.amber,
        );
      case GameKind.numberSum:
        const digits = ['4', '9', '2', '7', '', '5', '3', '8', '6'];
        final cell = s * 0.13, gap = s * 0.035;
        final left = s * 0.2, top = s * 0.27;
        for (var i = 0; i < 9; i++) {
          final rect = Rect.fromLTWH(
            left + (i % 3) * (cell + gap),
            top + (i ~/ 3) * (cell + gap),
            cell,
            cell,
          );
          canvas.drawRRect(
            RRect.fromRectAndRadius(rect, Radius.circular(s * 0.025)),
            Paint()..color = const Color(0xFF2C2C33),
          );
          if (digits[i].isNotEmpty) {
            _text(
              canvas,
              digits[i],
              rect.center,
              s * 0.075,
              const Color(0xFFB9B9C0),
            );
          }
        }
        for (var r = 0; r < 3; r++) {
          final o = Offset(
            left + 3 * (cell + gap) + cell * 0.45,
            top + r * (cell + gap) + cell / 2,
          );
          canvas.drawCircle(
            o,
            s * 0.045,
            r == 1
                ? (Paint()..color = ZenColors.jade)
                : line(const Color(0xFF55555E), 0.02),
          );
        }
      case GameKind.lights:
        final cell = s * 0.15, gap = s * 0.04;
        final left = (s - 3 * cell - 2 * gap) / 2;
        for (var i = 0; i < 9; i++) {
          final on = const [1, 3, 4, 5, 7].contains(i);
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(
                left + (i % 3) * (cell + gap),
                left + (i ~/ 3) * (cell + gap),
                cell,
                cell,
              ),
              Radius.circular(s * 0.04),
            ),
            Paint()..color = on ? ZenColors.amber : const Color(0xFF2C2C33),
          );
        }
      case GameKind.slide:
        final cell = s * 0.15, gap = s * 0.035;
        final left = s * 0.5 - (3 * cell + 2 * gap) / 2;
        const colors = [
          Color(0xFFE5B1AE),
          Color(0xFFE8D69C),
          Color(0xFFB9D4A7),
          Color(0xFFA2D1CF),
          Color(0xFFCFDDE6),
          Color(0xFFC2B5DC),
          Color(0xFFE7BFD3),
          Color(0xFFB4BEDF),
        ];
        for (var i = 0; i < 9; i++) {
          if (i == 5) continue;
          final k = i > 5 ? i - 1 : i;
          final rect = Rect.fromLTWH(
            left + (i % 3) * (cell + gap),
            left + (i ~/ 3) * (cell + gap),
            cell,
            cell,
          );
          canvas.drawRRect(
            RRect.fromRectAndRadius(rect, Radius.circular(s * 0.03)),
            Paint()..color = colors[k],
          );
        }
      case GameKind.flood:
        const cols = [
          [Color(0xFF5BB5D9), Color(0xFF5BB5D9), Color(0xFFF2B84B)],
          [Color(0xFF5BB5D9), Color(0xFFE57B7B), Color(0xFFF2B84B)],
          [Color(0xFF3FAE7A), Color(0xFFE57B7B), Color(0xFFE57B7B)],
        ];
        final cell = s * 0.17, gap = s * 0.025;
        final left = s * 0.5 - (cell * 3 + gap * 2) / 2;
        for (var r = 0; r < 3; r++) {
          for (var c = 0; c < 3; c++) {
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromLTWH(
                  left + c * (cell + gap),
                  left + r * (cell + gap),
                  cell,
                  cell,
                ),
                Radius.circular(s * 0.035),
              ),
              Paint()..color = cols[r][c],
            );
          }
        }
      case GameKind.binary:
        final o = Offset(s * 0.36, s * 0.5), m = Offset(s * 0.64, s * 0.5);
        canvas.drawCircle(o, s * 0.1, Paint()..color = ZenColors.amber);
        canvas.drawPath(
          Path.combine(
            PathOperation.difference,
            Path()..addOval(Rect.fromCircle(center: m, radius: s * 0.13)),
            Path()..addOval(
              Rect.fromCircle(
                center: m + Offset(s * 0.05, -s * 0.03),
                radius: s * 0.11,
              ),
            ),
          ),
          Paint()..color = const Color(0xFF8FA3E8),
        );
      case GameKind.tents:
        // Un arbre rond et une tente côte à côte.
        canvas.drawRect(
          Rect.fromLTWH(s * 0.28, s * 0.5, s * 0.05, s * 0.22),
          Paint()..color = const Color(0xFF8A6A4A),
        );
        canvas.drawCircle(
          Offset(s * 0.305, s * 0.38),
          s * 0.14,
          Paint()..color = const Color(0xFF3F9E6A),
        );
        canvas.drawPath(
          Path()
            ..moveTo(s * 0.64, s * 0.3)
            ..lineTo(s * 0.84, s * 0.72)
            ..lineTo(s * 0.44, s * 0.72)
            ..close(),
          Paint()..color = ZenColors.amber,
        );
        canvas.drawPath(
          Path()
            ..moveTo(s * 0.64, s * 0.5)
            ..lineTo(s * 0.7, s * 0.72)
            ..lineTo(s * 0.58, s * 0.72)
            ..close(),
          Paint()..color = const Color(0xFF3B2A0A),
        );
      case GameKind.hashi:
        final pts = [
          Offset(s * 0.27, s * 0.3),
          Offset(s * 0.73, s * 0.3),
          Offset(s * 0.27, s * 0.7),
          Offset(s * 0.73, s * 0.7),
        ];
        final bridge = line(const Color(0xFF9A9AA3), 0.02);
        for (final dy in [-s * 0.018, s * 0.018]) {
          canvas.drawLine(
            pts[0] + Offset(0, dy),
            pts[1] + Offset(0, dy),
            bridge,
          );
        }
        canvas.drawLine(pts[0], pts[2], bridge);
        canvas.drawLine(pts[1], pts[3], line(ZenColors.jade, 0.02));
        for (var i = 0; i < 4; i++) {
          canvas.drawCircle(
            pts[i],
            s * 0.085,
            Paint()
              ..color = i == 1 || i == 3
                  ? ZenColors.jade
                  : const Color(0xFF2C2C33),
          );
          _text(
            canvas,
            const ['3', '2', '2', '1'][i],
            pts[i],
            s * 0.1,
            i == 1 || i == 3 ? ZenColors.ink : const Color(0xFFD8D8DE),
          );
        }
      case GameKind.colorSort:
        const tints = [
          [Color(0xFFE5645F), Color(0xFF5B8DEF), Color(0xFFE5645F)],
          [Color(0xFF5B8DEF), Color(0xFFF2D15C)],
          [Color(0xFFF2D15C), Color(0xFF5B8DEF), Color(0xFFF2D15C)],
        ];
        final tw = s * 0.15, th = s * 0.46, gap = s * 0.07;
        final left = (s - (3 * tw + 2 * gap)) / 2, top = s * 0.27;
        for (var t = 0; t < 3; t++) {
          final rect = Rect.fromLTWH(left + t * (tw + gap), top, tw, th);
          final rr = RRect.fromRectAndCorners(
            rect,
            bottomLeft: Radius.circular(tw / 2),
            bottomRight: Radius.circular(tw / 2),
          );
          canvas.save();
          canvas.clipRRect(rr);
          for (var k = 0; k < tints[t].length; k++) {
            final h = th * 0.26;
            canvas.drawRect(
              Rect.fromLTWH(rect.left, rect.bottom - (k + 1) * h, tw, h),
              Paint()..color = tints[t][k],
            );
          }
          canvas.restore();
          canvas.drawRRect(
            rr.deflate(s * 0.01),
            line(const Color(0xFF55555E), 0.02),
          );
        }
      case GameKind.nonogram:
        const pic = [
          [0, 1, 1, 0],
          [1, 1, 1, 1],
          [1, 1, 1, 1],
          [0, 1, 1, 0],
        ];
        final cell = s * 0.13, gap = s * 0.03;
        final left = s * 0.5 - (4 * cell + 3 * gap) / 2;
        for (var r = 0; r < 4; r++) {
          for (var c = 0; c < 4; c++) {
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromLTWH(
                  left + c * (cell + gap),
                  left + r * (cell + gap),
                  cell,
                  cell,
                ),
                Radius.circular(s * 0.025),
              ),
              Paint()
                ..color = pic[r][c] == 1
                    ? ZenColors.cream
                    : const Color(0xFF2C2C33),
            );
          }
        }
      case GameKind.parcels:
        // Un petit jardin de 4×4 cases, découpé en quatre parcelles.
        const plots = [
          (0, 0, 2, 3, 2, '6'),
          (0, 3, 3, 1, 6, '3'),
          (2, 0, 2, 2, 7, '4'),
          (2, 2, 2, 1, 1, '2'),
        ];
        final cell = s * 0.155, left = s * 0.5 - cell * 2;
        for (final (r, c, h, w, tint, label) in plots) {
          final rect = Rect.fromLTWH(
            left + c * cell,
            left + r * cell,
            w * cell,
            h * cell,
          ).deflate(s * 0.012);
          canvas.drawRRect(
            RRect.fromRectAndRadius(rect, Radius.circular(s * 0.04)),
            Paint()..color = ZenColors.regions[tint],
          );
          _text(canvas, label, rect.center, s * 0.13, ZenColors.ink);
        }
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              left + 3 * cell,
              left + 3 * cell,
              cell,
              cell,
            ).deflate(s * 0.012),
            Radius.circular(s * 0.04),
          ),
          Paint()..color = const Color(0xFF2C2C33),
        );
      case GameKind.sudoku:
        final inner = Rect.fromLTWH(s * 0.2, s * 0.2, s * 0.6, s * 0.6);
        final thin = Paint()
          ..color = const Color(0xFF3A3A42)
          ..strokeWidth = s * 0.02;
        for (var i = 1; i < 3; i++) {
          final d = inner.left + inner.width * i / 3;
          canvas.drawLine(Offset(d, inner.top), Offset(d, inner.bottom), thin);
          final e = inner.top + inner.height * i / 3;
          canvas.drawLine(Offset(inner.left, e), Offset(inner.right, e), thin);
        }
        for (final (x, y, n, hl) in [
          (0, 0, '1', false),
          (2, 0, '7', false),
          (1, 1, '5', true),
          (0, 2, '3', false),
          (2, 2, '9', false),
        ]) {
          final o = Offset(
            inner.left + inner.width * (x + 0.5) / 3,
            inner.top + inner.height * (y + 0.5) / 3,
          );
          if (hl) {
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromCenter(center: o, width: s * 0.17, height: s * 0.17),
                Radius.circular(s * 0.04),
              ),
              Paint()..color = ZenColors.amber.withValues(alpha: 0.3),
            );
          }
          _text(
            canvas,
            n,
            o,
            s * 0.11,
            hl ? ZenColors.amber : const Color(0xFFD8D8DE),
          );
        }
    }
  }

  @override
  bool shouldRepaint(_ArtPainter old) => old.kind != kind;
}
