import 'package:material_ui/material_ui.dart';

import '../../../core/progress/game_kind.dart';
import '../../../core/tutorial/demo_kit.dart';
import '../../../core/tutorial/game_tutorial.dart';

/// Une touche en (r, c) sur une grille 3×3 : la case et ses voisines.
bool _near(int r, int c, int pr, int pc) =>
    (r - pr).abs() + (c - pc).abs() <= 1;

/// Grille 3×3 : [lit] dit si la case (r, c) est allumée ; le doigt appuie en
/// [finger] (si non nul) avec une pression [press].
Widget _board(
  BuildContext context, {
  required bool Function(int r, int c) lit,
  (int, int)? finger,
  double press = 0,
  bool fingerVisible = true,
  Widget? Function(int r, int c)? cellChild,
}) {
  final c = DemoColors.of(context);
  return SizedBox(
    width: 150,
    child: DemoGrid(
      rows: 3,
      cols: 3,
      cellColor: (r, col) => lit(r, col) ? GameKind.lights.color : c.cell,
      cellChild: cellChild,
      overlay: finger == null
          ? null
          : (cell, gap) => Stack(
              children: [
                DemoFingerAt(
                  at: demoCellCenter(finger.$1, finger.$2, cell, gap),
                  press: press,
                  visible: fingerVisible,
                ),
              ],
            ),
    ),
  );
}

Widget _stars(BuildContext context, double t) {
  final c = DemoColors.of(context);
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 0; i < 3; i++)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Icon(
            Icons.star_rounded,
            size: 30,
            color: Color.lerp(
              c.cell,
              GameKind.lights.color,
              demoPhase(t, 0.15 + i * 0.2, 0.3 + i * 0.2),
            ),
          ),
        ),
    ],
  );
}

GameTutorial lightsTutorial() => GameTutorial(
  steps: [
    TutorialStep(
      title: 'Éteindre la grille',
      text:
          'Certaines cases sont allumées. Ton but : les éteindre toutes, '
          'jusqu’à ce que la grille soit entièrement sombre.',
      restAt: 0.9,
      demo: (context, t) {
        // Les lumières s'éteignent l'une après l'autre.
        const order = [(0, 1), (1, 0), (1, 1), (1, 2), (2, 1)];
        return _board(
          context,
          lit: (r, c) {
            final k = order.indexOf((r, c));
            return k >= 0 && demoPhase(t, 0.2 + k * 0.12, 0.3 + k * 0.12) < 0.5;
          },
        );
      },
    ),
    TutorialStep(
      title: 'Une touche, cinq cases',
      text:
          'Toucher une case inverse sa lumière et celle de ses quatre '
          'voisines : celles du dessus, du dessous, de gauche et de droite.',
      restAt: 0.6,
      demo: (context, t) {
        final press = demoPhase(t, 0.3, 0.5);
        return _board(
          context,
          lit: (r, c) => _near(r, c, 1, 1) && press > 0.5,
          finger: (1, 1),
          press: press,
          fingerVisible: t < 0.8,
        );
      },
    ),
    TutorialStep(
      title: 'Les bords comptent moins',
      text:
          'Dans un coin, une touche n’agit que sur trois cases ; sur un '
          'bord, sur quatre. Pas de diagonale, pas de bouclage.',
      restAt: 0.6,
      demo: (context, t) {
        final press = demoPhase(t, 0.3, 0.5);
        return _board(
          context,
          lit: (r, c) => _near(r, c, 0, 0) && press > 0.5,
          finger: (0, 0),
          press: press,
          fingerVisible: t < 0.8,
        );
      },
    ),
    TutorialStep(
      title: 'Étoiles et objectif',
      text:
          'En haut, tu vois ton nombre de touches et l’objectif. Atteins '
          'l’objectif pour trois étoiles : un peu plus, deux ; sinon une.',
      restAt: 0.9,
      demo: (context, t) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: _board(context, lit: (r, c) => false)),
          const SizedBox(height: 14),
          _stars(context, t),
        ],
      ),
    ),
    TutorialStep(
      title: 'Indice et annulation',
      text:
          'Bloqué ? L’indice entoure la case à toucher. Une touche de '
          'trop ? Annuler la reprend, sans pénalité cachée.',
      restAt: 0.55,
      demo: (context, t) {
        final c = DemoColors.of(context);
        final pulse = demoPulse(t, 0.15, 0.55);
        return _board(
          context,
          lit: (r, c) => _near(r, c, 1, 1),
          cellChild: (r, col) => (r, col) == (1, 1)
              ? DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: c.ink.withValues(alpha: pulse),
                      width: 3,
                    ),
                  ),
                  child: const SizedBox.expand(),
                )
              : null,
        );
      },
    ),
  ],
);
