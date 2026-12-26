import 'package:material_ui/material_ui.dart';

import '../../../core/progress/game_kind.dart';
import '../../../core/tutorial/demo_kit.dart';
import '../../../core/tutorial/game_tutorial.dart';

/// Mini-grille 5×5 : régions (A–E) et position du roi de chacune.
const _regions = [
  [0, 0, 1, 1, 1],
  [0, 3, 1, 1, 2],
  [3, 3, 3, 2, 2],
  [3, 3, 4, 4, 2],
  [3, 4, 4, 4, 4],
];

/// Colonne du roi pour chaque ligne.
const _kings = [0, 2, 4, 1, 3];

Color _regionColor(BuildContext context, int region) {
  final base = HSLColor.fromColor(GameKind.kings.color);
  final dark = Theme.of(context).brightness == Brightness.dark;
  return base
      .withHue((base.hue + region * 62) % 360)
      .withSaturation(0.42)
      .withLightness(dark ? 0.34 : 0.8)
      .toColor();
}

Widget _king(BuildContext context, {double scale = 1, Color? color}) =>
    Transform.scale(
      scale: scale,
      child: Icon(
        Icons.workspace_premium_rounded,
        size: 26,
        color: color ?? DemoColors.of(context).ink,
      ),
    );

Widget _dot(BuildContext context, {double scale = 1}) => Transform.scale(
  scale: scale,
  child: Container(
    width: 10,
    height: 10,
    decoration: BoxDecoration(
      color: DemoColors.of(context).muted,
      shape: BoxShape.circle,
    ),
  ),
);

/// Grille de démo 5×5 colorée ; [content] donne le contenu de chaque case et
/// [fingers] les doigts (dessinés par-dessus).
Widget _board(
  BuildContext context, {
  Widget? Function(int r, int c)? content,
  List<Widget> Function(double cell, double gap)? fingers,
}) {
  return SizedBox(
    width: 170,
    child: DemoGrid(
      rows: 5,
      cols: 5,
      gap: 3,
      radius: 6,
      cellColor: (r, c) => _regionColor(context, _regions[r][c]),
      cellChild: content,
      overlay: fingers == null
          ? null
          : (cell, gap) =>
                Stack(clipBehavior: Clip.none, children: fingers(cell, gap)),
    ),
  );
}

GameTutorial kingsTutorial() => GameTutorial(
  loop: const Duration(milliseconds: 3600),
  steps: [
    TutorialStep(
      title: 'Un roi par zone',
      text:
          'Place un roi dans chaque ligne, chaque colonne et chaque couleur : '
          'un seul à chaque fois.',
      restAt: 0.95,
      demo: (context, t) => _board(
        context,
        content: (r, c) {
          if (_kings[r] != c) return null;
          final p = demoPhase(t, 0.08 + r * 0.14, 0.2 + r * 0.14);
          return p <= 0 ? null : _king(context, scale: p);
        },
      ),
    ),
    TutorialStep(
      title: 'Un repère, c’est libre',
      text:
          'Touche une case pour poser un rond de brouillon. Touche-le de '
          'nouveau pour l’effacer.',
      restAt: 0.45,
      demo: (context, t) {
        final shown = t >= 0.28 && t < 0.78;
        return _board(
          context,
          content: (r, c) => r == 3 && c == 3 && shown
              ? _dot(context, scale: t < 0.5 ? demoPhase(t, 0.28, 0.4) : 1)
              : null,
          fingers: (cell, gap) {
            final at = demoCellCenter(3, 3, cell, gap);
            final press = t < 0.55
                ? demoPhase(t, 0.2, 0.34)
                : demoPhase(t, 0.62, 0.76);
            return [DemoFingerAt(at: at, press: press, visible: t < 0.9)];
          },
        );
      },
    ),
    TutorialStep(
      title: 'Deux touches, un roi',
      text:
          'Touche deux fois la même case pour y poser un roi. Garder le doigt '
          'appuyé marche aussi.',
      restAt: 0.85,
      demo: (context, t) => _board(
        context,
        content: (r, c) {
          if (r != 1 || c != 2) return null;
          final p = demoPhase(t, 0.55, 0.65);
          return p <= 0 ? null : _king(context, scale: p);
        },
        fingers: (cell, gap) {
          final at = demoCellCenter(1, 2, cell, gap);
          final press = t < 0.45
              ? demoPhase(t, 0.15, 0.3)
              : demoPhase(t, 0.4, 0.55);
          return [DemoFingerAt(at: at, press: press, visible: t < 0.85)];
        },
      ),
    ),
    TutorialStep(
      title: 'Les cases bloquées',
      text:
          'Un roi bien placé reste en place. Sa ligne, sa colonne, sa couleur '
          'et ses voisines se couvrent de ronds.',
      restAt: 0.9,
      demo: (context, t) {
        bool blocked(int r, int c) =>
            !(r == 1 && c == 2) &&
            (r == 1 ||
                c == 2 ||
                _regions[r][c] == _regions[1][2] ||
                ((r - 1).abs() <= 1 && (c - 2).abs() <= 1));
        return _board(
          context,
          content: (r, c) {
            if (r == 1 && c == 2) return _king(context);
            if (!blocked(r, c)) return null;
            final p = demoPhase(t, 0.25 + (r + c) * 0.04, 0.4 + (r + c) * 0.04);
            return p <= 0 ? null : _dot(context, scale: p);
          },
        );
      },
    ),
    TutorialStep(
      title: 'Une erreur coûte une vie',
      text:
          'Un roi mal placé ne reste pas : il laisse un rond et te coûte une '
          'vie. Pose des repères pour réfléchir sans risque.',
      restAt: 0.85,
      demo: (context, t) {
        final error = Theme.of(context).colorScheme.error;
        return _board(
          context,
          content: (r, c) {
            if (r != 2 || c != 1) return null;
            if (t < 0.5) {
              final p = demoPhase(t, 0.3, 0.4);
              return p <= 0 ? null : _king(context, scale: p, color: error);
            }
            return _dot(context, scale: demoPhase(t, 0.55, 0.65));
          },
          fingers: (cell, gap) {
            final at = demoCellCenter(2, 1, cell, gap);
            final press = t < 0.4 ? demoPhase(t, 0.1, 0.3) : 0.0;
            return [DemoFingerAt(at: at, press: press, visible: t < 0.5)];
          },
        );
      },
    ),
  ],
);
