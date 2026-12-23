import 'dart:async';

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
///
/// Avec [animate], les galets tombent l'un après l'autre (le plus grand
/// d'abord) ; [onLand] est appelé à chaque pose, avec l'indice du galet.
class PebbleStack extends StatefulWidget {
  const PebbleStack({
    super.key,
    this.size = 64,
    this.animate = false,
    this.delay = Duration.zero,
    this.onLand,
  });

  final double size;
  final bool animate;
  final Duration delay;
  final ValueChanged<int>? onLand;

  /// Durée entre deux galets, et durée de chute d'un galet.
  static const stagger = Duration(milliseconds: 170);
  static const fall = Duration(milliseconds: 340);

  @override
  State<PebbleStack> createState() => _PebbleStackState();
}

class _PebbleStackState extends State<PebbleStack>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  final _timers = <Timer>[];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null || !widget.animate) return;
    if (MediaQuery.disableAnimationsOf(context)) return;
    final total = widget.delay + PebbleStack.stagger * 2 + PebbleStack.fall;
    _controller = AnimationController(vsync: this, duration: total)..forward();
    for (var i = 0; i < 3; i++) {
      final at =
          widget.delay + PebbleStack.stagger * i + PebbleStack.fall * 0.6;
      _timers.add(Timer(at, () => widget.onLand?.call(i)));
    }
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    _controller?.dispose();
    super.dispose();
  }

  /// Galet [i] : chute depuis le haut, léger rebond, fondu en entrée.
  Widget _drop(int i, Widget child) {
    final c = _controller;
    if (c == null) return child;
    final total = c.duration!.inMilliseconds;
    final begin =
        (widget.delay + PebbleStack.stagger * i).inMilliseconds / total;
    final end = begin + PebbleStack.fall.inMilliseconds / total;
    final window = Interval(begin, end.clamp(0, 1).toDouble());
    const fadeIn = Interval(0, 0.35, curve: Curves.easeOut);
    return AnimatedBuilder(
      animation: c,
      builder: (context, child) {
        final t = window.transform(c.value);
        return Opacity(
          opacity: fadeIn.transform(t),
          child: Transform.translate(
            offset: Offset(
              0,
              -widget.size * 0.7 * (1 - Curves.bounceOut.transform(t)),
            ),
            child: child,
          ),
        );
      },
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    return SizedBox(
      width: size,
      // Le galet du haut finit à 0,56 + 0,56 × 0,72 ≈ 0,96 de la largeur.
      height: size * 0.97,
      child: Stack(
        alignment: Alignment.bottomCenter,
        clipBehavior: Clip.none,
        children: [
          Positioned(
            bottom: 0,
            child: _drop(
              0,
              Pebble(
                size: size,
                color: ZenColors.sand,
                edge: ZenColors.sandDark,
              ),
            ),
          ),
          Positioned(
            bottom: size * 0.3,
            child: _drop(
              1,
              Pebble(
                size: size * 0.8,
                color: ZenColors.jade,
                edge: ZenColors.jadeDark,
              ),
            ),
          ),
          Positioned(
            bottom: size * 0.56,
            child: _drop(
              2,
              Pebble(
                size: size * 0.56,
                color: ZenColors.amber,
                edge: ZenColors.amberDark,
              ),
            ),
          ),
        ],
      ),
    );
  }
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
