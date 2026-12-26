import 'package:material_ui/material_ui.dart';

import '../../../core/tutorial/demo_kit.dart';
import '../../../core/tutorial/game_tutorial.dart';
import '../ui/flood_painter.dart';

/// Grille 4×4 de départ (indices dans [floodColors]).
const _start4 = [
  [0, 1, 1, 2],
  [3, 1, 0, 2],
  [3, 3, 0, 0],
  [2, 3, 1, 0],
];

/// Grille 3×3 : la zone du coin (0,0) est corail ; l'ambre voisin sera absorbé.
const _start3 = [
  [0, 1, 1],
  [0, 2, 1],
  [3, 2, 2],
];

/// Une couleur de la palette, avec forme facultative et liseré d'indice.
class _Tile extends StatelessWidget {
  const _Tile({
    required this.color,
    this.shape = 0,
    this.ring = 0,
    this.size = 36,
  });

  final int color;
  final double shape;
  final double ring;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: floodColors[color],
      borderRadius: BorderRadius.circular(12),
      border: ring > 0
          ? Border.all(
              color: DemoColors.of(context).ink.withValues(alpha: ring),
              width: 3,
            )
          : null,
    ),
    child: shape > 0
        ? Opacity(
            opacity: shape,
            child: CustomPaint(painter: _ShapePainter(color)),
          )
        : null,
  );
}

class _ShapePainter extends CustomPainter {
  _ShapePainter(this.color);

  final int color;

  @override
  void paint(Canvas canvas, Size size) => paintFloodShape(
    canvas,
    color,
    size.center(Offset.zero),
    size.width * 0.2,
    Paint()..color = const Color(0x8C1C1C21),
  );

  @override
  bool shouldRepaint(_ShapePainter old) => old.color != color;
}

/// Grille plate : [color] donne l'indice de couleur de chaque case.
Widget _grid(
  int n,
  int Function(int r, int c) color, {
  Color? Function(int r, int c)? paint,
  double width = 150,
}) => SizedBox(
  width: width,
  child: DemoGrid(
    rows: n,
    cols: n,
    cellColor: (r, c) => paint?.call(r, c) ?? floodColors[color(r, c)],
  ),
);

/// Onde de recoloration : les cases de [cells] (distance Manhattan au coin)
/// passent à [to] au fil de [p] (0→1).
Color _wave(int from, int to, int dist, int maxDist, double p) {
  final k = (p * (maxDist + 2) - dist).clamp(0.0, 1.0);
  return Color.lerp(floodColors[from], floodColors[to], k)!;
}

GameTutorial floodTutorial() => GameTutorial(
  loop: const Duration(milliseconds: 3600),
  steps: [
    TutorialStep(
      title: 'Une seule couleur',
      text:
          'Le but : que toute la grille ne fasse plus qu’une couleur, '
          'en un nombre de coups limité.',
      restAt: 0.9,
      demo: (context, t) {
        final p = demoPhase(t, 0.25, 0.85);
        return _grid(
          4,
          (r, c) => _start4[r][c],
          paint: (r, c) => _wave(_start4[r][c], 2, r + c, 6, p),
        );
      },
    ),
    TutorialStep(
      title: 'La zone du coin',
      text:
          'Touche une couleur de la palette : la zone du coin haut gauche '
          'devient de cette couleur et absorbe ses voisines.',
      restAt: 0.85,
      demo: (context, t) {
        final press = demoPhase(t, 0.2, 0.4);
        final p = demoPhase(t, 0.4, 0.8);
        // Zone du coin : (0,0) et (1,0). Absorbées : ambre connexe.
        const absorbed = {(0, 1): 1, (0, 2): 2, (1, 2): 3};
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _grid(
              3,
              (r, c) => _start3[r][c],
              width: 108,
              paint: (r, c) {
                final inCorner = (r == 0 && c == 0) || (r == 1 && c == 0);
                if (inCorner) return _wave(0, 1, 0, 0, p);
                final d = absorbed[(r, c)];
                if (d != null) return floodColors[1];
                return null;
              },
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: 4 * 36 + 3 * 10,
              height: 36,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (final k in [0, 1, 2, 3]) _Tile(color: k),
                    ],
                  ),
                  DemoFingerAt(
                    at: const Offset(36 + 10 + 18, 18),
                    press: press,
                    size: 28,
                    visible: t < 0.6,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    ),
    TutorialStep(
      title: 'Un budget de coups',
      text:
          'Chaque couleur choisie compte pour un coup. La jauge te montre '
          'ceux qui restent : unifie tout avant qu’elle soit vide.',
      restAt: 0.8,
      demo: (context, t) {
        final c = DemoColors.of(context);
        final used = demoPhase(t, 0.15, 0.8) * 4;
        final shown = used.floor();
        return SizedBox(
          width: 190,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Coups',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: c.muted,
                    ),
                  ),
                  Text(
                    '$shown / 5',
                    style: TextStyle(fontWeight: FontWeight.w700, color: c.ink),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  height: 14,
                  child: Stack(
                    children: [
                      Positioned.fill(child: ColoredBox(color: c.cell)),
                      FractionallySizedBox(
                        widthFactor: ((5 - used) / 5).clamp(0.0, 1.0),
                        child: ColoredBox(color: floodColors[2]),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    ),
    TutorialStep(
      title: 'Le bouton Formes',
      text:
          'Les couleurs se confondent ? Active Formes : chaque couleur '
          'reçoit un symbole distinct, sur la palette et sur la grille.',
      restAt: 0.8,
      demo: (context, t) {
        final s = demoPhase(t, 0.3, 0.55);
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final k in [0, 1, 2, 3, 4, 5])
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: _Tile(color: k, shape: s, size: 40),
              ),
          ],
        );
      },
    ),
    TutorialStep(
      title: 'Indice et annulation',
      text:
          'L’indice entoure la couleur conseillée dans la palette. '
          'Annuler reprend ton dernier coup, autant de fois que tu veux.',
      restAt: 0.4,
      demo: (context, t) {
        final c = DemoColors.of(context);
        final hint = demoPulse(t, 0.1, 0.55);
        final undo = demoPulse(t, 0.6, 0.9);
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final k in [0, 1, 2, 3])
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: _Tile(color: k, ring: k == 2 ? hint : 0),
              ),
            const SizedBox(width: 12),
            Icon(
              Icons.undo_rounded,
              size: 32,
              color: Color.lerp(c.muted, c.accent, undo),
            ),
          ],
        );
      },
    ),
    const TutorialStep(
      title: 'Garde le coin en tête',
      text:
          'Choisis plutôt une couleur très présente autour de ta zone : '
          'elle gagne beaucoup de terrain. Aucun chrono, prends ton temps.',
    ),
  ],
);
