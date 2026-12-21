import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Un galet plat, motif de l'icône : sert pour les vies et la monnaie.
class Pebble extends StatelessWidget {
  const Pebble({
    super.key,
    this.size = 20,
    this.color = ZenColors.sand,
    this.edge = ZenColors.sandDark,
    this.filled = true,
  });

  final double size;
  final Color color;
  final Color edge;
  final bool filled;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size(size, size * 0.72),
    painter: PebblePainter(
      color: filled ? color : color.withValues(alpha: 0.18),
      edge: filled ? edge : edge.withValues(alpha: 0.25),
    ),
  );
}

class PebblePainter extends CustomPainter {
  const PebblePainter({required this.color, required this.edge});

  final Color color;
  final Color edge;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    final body = Rect.fromLTWH(0, h * 0.08, size.width, h * 0.84);
    canvas.drawOval(body.shift(Offset(0, h * 0.08)), Paint()..color = edge);
    canvas.drawOval(body, Paint()..color = color);
    // Reflet doux en haut à gauche.
    canvas.drawOval(
      Rect.fromLTWH(size.width * 0.18, h * 0.2, size.width * 0.42, h * 0.3),
      Paint()..color = Colors.white.withValues(alpha: 0.22),
    );
  }

  @override
  bool shouldRepaint(PebblePainter old) =>
      old.color != color || old.edge != edge;
}

/// La pile de trois galets de l'icône.
class PebbleStack extends StatelessWidget {
  const PebbleStack({super.key, this.size = 64});

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    // Le galet du haut finit à 0,56 + 0,56 × 0,72 ≈ 0,96 de la largeur.
    height: size * 0.97,
    child: Stack(
      alignment: Alignment.bottomCenter,
      clipBehavior: Clip.none,
      children: [
        Positioned(
          bottom: 0,
          child: Pebble(
            size: size,
            color: ZenColors.sand,
            edge: ZenColors.sandDark,
          ),
        ),
        Positioned(
          bottom: size * 0.3,
          child: Pebble(
            size: size * 0.8,
            color: ZenColors.jade,
            edge: ZenColors.jadeDark,
          ),
        ),
        Positioned(
          bottom: size * 0.56,
          child: Pebble(
            size: size * 0.56,
            color: ZenColors.amber,
            edge: ZenColors.amberDark,
          ),
        ),
      ],
    ),
  );
}

/// Compteur de galets.
class PebbleCount extends StatelessWidget {
  const PebbleCount(this.count, {super.key, this.size = 18, this.style});

  final int count;
  final double size;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Pebble(size: size),
      SizedBox(width: size * 0.4),
      TweenAnimationBuilder<int>(
        tween: IntTween(end: count),
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => Text(
          '$v',
          style:
              style ??
              Theme.of(context).textTheme.titleMedium?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
        ),
      ),
    ],
  );
}
