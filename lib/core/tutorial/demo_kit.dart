import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Boîte à outils pour dessiner les mini-démos des tutoriels, dans un style
/// homogène (formes plates, couleurs du thème, aucune ombre).
///
/// Toutes les valeurs d'animation dérivent de `t` (0→1, en boucle).

/// Progression de [t] dans la fenêtre [from]–[to], bornée à 0–1 et adoucie.
double demoPhase(double t, double from, double to) {
  if (to <= from) return t >= to ? 1 : 0;
  final x = ((t - from) / (to - from)).clamp(0.0, 1.0);
  return Curves.easeInOut.transform(x);
}

/// Pulsation douce 0→1→0 sur une fenêtre [from]–[to] (0 en dehors).
double demoPulse(double t, double from, double to) {
  final x = demoPhase(t, from, to);
  return math.sin(x * math.pi);
}

/// Interpolation de position le long d'une fenêtre de [t].
Offset demoLerp(Offset a, Offset b, double t, double from, double to) =>
    Offset.lerp(a, b, demoPhase(t, from, to))!;

/// Couleurs de base des démos, tirées du thème.
class DemoColors {
  const DemoColors(this.scheme);

  factory DemoColors.of(BuildContext context) =>
      DemoColors(Theme.of(context).colorScheme);

  final ColorScheme scheme;

  Color get cell => scheme.surfaceContainerHigh;
  Color get line => scheme.outlineVariant;
  Color get accent => scheme.primary;
  Color get accentSoft => scheme.primaryContainer;
  Color get ink => scheme.onSurface;
  Color get muted => scheme.onSurfaceVariant;
}

/// Zone de démo : fond doux arrondi, contenu centré sur un carré maximal.
class DemoStage extends StatelessWidget {
  const DemoStage({super.key, required this.child, this.height = 190});

  final Widget child;
  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: height,
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: scheme.outlineVariant, width: 1.5),
      ),
      child: Center(child: child),
    );
  }
}

/// Grille de [rows]×[cols] cases carrées. [cellColor] donne le remplissage de
/// chaque case (null = couleur neutre) ; [cellChild] un contenu facultatif
/// (chiffre, icône…). La grille se cale sur la taille disponible.
class DemoGrid extends StatelessWidget {
  const DemoGrid({
    super.key,
    required this.rows,
    required this.cols,
    this.cellColor,
    this.cellChild,
    this.gap = 4,
    this.radius = 8,
    this.overlay,
  });

  final int rows;
  final int cols;
  final Color? Function(int row, int col)? cellColor;
  final Widget? Function(int row, int col)? cellChild;
  final double gap;
  final double radius;

  /// Dessiné par-dessus la grille ; reçoit la taille d'une case et l'écart
  /// pour calculer des positions (voir [demoCellCenter]).
  final Widget Function(double cell, double gap)? overlay;

  @override
  Widget build(BuildContext context) {
    final colors = DemoColors.of(context);
    return AspectRatio(
      aspectRatio: cols / rows,
      child: LayoutBuilder(
        builder: (context, box) {
          // La case la plus grande qui tienne aussi en hauteur : le cadre de
          // la démo est plus bas que large.
          final cell = math.min(
            (box.maxWidth - gap * (cols - 1)) / cols,
            (box.maxHeight - gap * (rows - 1)) / rows,
          );
          final grid = Stack(
            clipBehavior: Clip.none,
            children: [
              for (var r = 0; r < rows; r++)
                for (var c = 0; c < cols; c++)
                  Positioned(
                    left: c * (cell + gap),
                    top: r * (cell + gap),
                    width: cell,
                    height: cell,
                    child: DemoCell(
                      color: cellColor?.call(r, c) ?? colors.cell,
                      radius: radius,
                      child: cellChild?.call(r, c),
                    ),
                  ),
              if (overlay != null) Positioned.fill(child: overlay!(cell, gap)),
            ],
          );
          return Center(
            child: SizedBox(
              width: cols * cell + gap * (cols - 1),
              height: rows * cell + gap * (rows - 1),
              child: grid,
            ),
          );
        },
      ),
    );
  }
}

/// Centre de la case ([row], [col]) d'une [DemoGrid], pour y poser un doigt
/// ou une flèche.
Offset demoCellCenter(int row, int col, double cell, double gap) =>
    Offset(col * (cell + gap) + cell / 2, row * (cell + gap) + cell / 2);

/// Une case : aplat arrondi, contenu centré, liseré facultatif.
class DemoCell extends StatelessWidget {
  const DemoCell({
    super.key,
    this.color,
    this.child,
    this.radius = 8,
    this.borderColor,
  });

  final Color? color;
  final Widget? child;
  final double radius;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final colors = DemoColors.of(context);
    return Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color ?? colors.cell,
        borderRadius: BorderRadius.circular(radius),
        border: borderColor == null
            ? null
            : Border.all(color: borderColor!, width: 2),
      ),
      child: child,
    );
  }
}

/// Texte court dans une case (chiffre, indice).
class DemoLabel extends StatelessWidget {
  const DemoLabel(this.text, {super.key, this.color, this.size = 18});

  final String text;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      text,
      style: TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w700,
        color: color ?? DemoColors.of(context).ink,
      ),
    ),
  );
}

/// Un doigt qui touche : disque translucide + onde quand [press] (0→1) monte.
/// À placer dans un [Stack] avec [Positioned] ou via [DemoFingerAt].
class DemoFinger extends StatelessWidget {
  const DemoFinger({super.key, this.press = 0, this.size = 36});

  /// 0 = levé, 1 = appuyé (l'onde grandit puis s'efface sur 0→1).
  final double press;
  final double size;

  @override
  Widget build(BuildContext context) {
    final accent = DemoColors.of(context).accent;
    return SizedBox(
      width: size * 2,
      height: size * 2,
      child: CustomPaint(painter: _FingerPainter(accent, press, size)),
    );
  }
}

class _FingerPainter extends CustomPainter {
  _FingerPainter(this.color, this.press, this.size);

  final Color color;
  final double press;
  final double size;

  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero);
    final r = size / 2;
    if (press > 0 && press < 1) {
      canvas.drawCircle(
        c,
        r + (size * 0.6) * press,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = color.withValues(alpha: 0.5 * (1 - press)),
      );
    }
    final scale = 1 - 0.18 * math.sin(press.clamp(0.0, 1.0) * math.pi);
    canvas.drawCircle(
      c,
      r * scale,
      Paint()..color = color.withValues(alpha: 0.85),
    );
  }

  @override
  bool shouldRepaint(_FingerPainter old) =>
      old.press != press || old.color != color || old.size != size;
}

/// Pose un [DemoFinger] centré sur [at] (coordonnées du parent).
class DemoFingerAt extends StatelessWidget {
  const DemoFingerAt({
    super.key,
    required this.at,
    this.press = 0,
    this.size = 36,
    this.visible = true,
  });

  final Offset at;
  final double press;
  final double size;
  final bool visible;

  @override
  Widget build(BuildContext context) => Positioned(
    left: at.dx - size,
    top: at.dy - size,
    child: Opacity(
      opacity: visible ? 1 : 0,
      child: DemoFinger(press: press, size: size),
    ),
  );
}

/// Flèche de [from] vers [to] (coordonnées du parent). [progress] (0→1) la
/// trace peu à peu.
class DemoArrow extends StatelessWidget {
  const DemoArrow({
    super.key,
    required this.from,
    required this.to,
    this.progress = 1,
    this.color,
    this.width = 4,
  });

  final Offset from;
  final Offset to;
  final double progress;
  final Color? color;
  final double width;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: CustomPaint(
      size: Size.infinite,
      painter: _ArrowPainter(
        from,
        to,
        progress,
        color ?? DemoColors.of(context).accent,
        width,
      ),
    ),
  );
}

class _ArrowPainter extends CustomPainter {
  _ArrowPainter(this.from, this.to, this.progress, this.color, this.width);

  final Offset from;
  final Offset to;
  final double progress;
  final Color color;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    final end = Offset.lerp(from, to, progress.clamp(0.0, 1.0))!;
    final paint = Paint()
      ..color = color
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawLine(from, end, paint);
    final angle = (to - from).direction;
    final head = width * 3;
    for (final side in const [-1, 1]) {
      canvas.drawLine(
        end,
        end - Offset.fromDirection(angle + side * 0.5, head),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_ArrowPainter old) =>
      old.from != from ||
      old.to != to ||
      old.progress != progress ||
      old.color != color ||
      old.width != width;
}
