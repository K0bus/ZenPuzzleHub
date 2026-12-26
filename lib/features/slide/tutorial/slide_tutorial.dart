import 'package:material_ui/material_ui.dart';

import '../../../core/progress/game_kind.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/tutorial/demo_kit.dart';
import '../../../core/tutorial/game_tutorial.dart';

/// Une tuile numérotée à une position (fractionnaire) de la grille.
typedef _Tile = ({int n, double r, double c});

// Mêmes quatre coins que le mode Dégradé du jeu.
const _corners = [
  Color(0xFFE5B1AE),
  Color(0xFFE8D69C),
  Color(0xFFA2D1CF),
  Color(0xFFC2B5DC),
];

Color _gradientOf(int number, int n) {
  final goal = number - 1;
  final fx = (goal % n) / (n - 1);
  final fy = (goal ~/ n) / (n - 1);
  final top = Color.lerp(_corners[0], _corners[1], fx)!;
  final bottom = Color.lerp(_corners[2], _corners[3], fx)!;
  return Color.lerp(top, bottom, fy)!;
}

/// Tuile du taquin 3×3 : [from] → [to] (ligne, colonne) selon [p] (0..1).
_Tile _tile(int n, (int, int) from, (int, int) to, double p) => (
  n: n,
  r: from.$1 + (to.$1 - from.$1) * p,
  c: from.$2 + (to.$2 - from.$2) * p,
);

/// Tuiles immobiles à leur place rangée, sauf celles de [skip].
List<_Tile> _still(Set<int> skip) {
  final out = <_Tile>[];
  for (var n = 1; n <= 8; n++) {
    if (skip.contains(n)) continue;
    out.add((n: n, r: (n - 1) ~/ 3 * 1.0, c: (n - 1) % 3 * 1.0));
  }
  return out;
}

Widget _board(
  BuildContext context, {
  required List<_Tile> tiles,
  double width = 150,
  bool gradient = false,
  int? hinted,
  double hintAmount = 0,
  Offset Function(double cell, double gap)? finger,
  double press = 0,
  bool showFinger = false,
}) {
  final c = DemoColors.of(context);
  return SizedBox(
    width: width,
    child: DemoGrid(
      rows: 3,
      cols: 3,
      gap: width < 120 ? 3 : 4,
      radius: width < 120 ? 6 : 8,
      cellColor: (r, col) => c.cell.withAlpha(110),
      overlay: (cell, gap) => Stack(
        children: [
          for (final t in tiles)
            Positioned(
              left: t.c * (cell + gap),
              top: t.r * (cell + gap),
              width: cell,
              height: cell,
              child: DemoCell(
                radius: width < 120 ? 6 : 8,
                color: gradient
                    ? _gradientOf(t.n, 3)
                    : GameKind.slide.color.withValues(alpha: 0.45),
                borderColor: t.n == hinted
                    ? ZenColors.amber.withValues(alpha: hintAmount)
                    : null,
                child: DemoLabel(
                  '${t.n}',
                  size: gradient ? 11 : (width < 120 ? 14 : 20),
                  color: gradient ? ZenColors.ink.withValues(alpha: 0.5) : null,
                ),
              ),
            ),
          if (showFinger && finger != null)
            DemoFingerAt(at: finger(cell, gap), press: press, size: 30),
        ],
      ),
    ),
  );
}

GameTutorial slideTutorial() => GameTutorial(
  loop: const Duration(milliseconds: 3600),
  steps: [
    TutorialStep(
      title: 'Remettre dans l’ordre',
      text:
          'Les tuiles sont mélangées. Range-les de 1 jusqu’à la dernière, '
          'la case vide finit en bas à droite.',
      restAt: 0.9,
      demo: (context, t) {
        // 8 revient en place : la grille est rangée.
        final p = demoPhase(t, 0.3, 0.7);
        return _board(
          context,
          tiles: [
            ..._still({8}),
            _tile(8, (2, 1), (2, 2), p),
          ],
        );
      },
    ),
    TutorialStep(
      title: 'Touche une tuile',
      text:
          'Touche une tuile voisine de la case vide : elle glisse dans '
          'la place libre. Rien d’autre ne bouge.',
      restAt: 0.7,
      demo: (context, t) {
        final p = demoPhase(t, 0.4, 0.6);
        return _board(
          context,
          tiles: [
            ..._still({6, 8}),
            (n: 8, r: 2, c: 1),
            _tile(6, (2, 2), (1, 2), p),
          ],
          showFinger: t < 0.85,
          press: demoPulse(t, 0.3, 0.55),
          finger: (cell, gap) => demoCellCenter(2, 2, cell, gap),
        );
      },
    ),
    TutorialStep(
      title: 'Glisse toute une rangée',
      text:
          'Tu peux aussi glisser le doigt : toutes les tuiles alignées '
          'entre ton doigt et la case vide avancent ensemble.',
      restAt: 0.8,
      demo: (context, t) {
        final p = demoPhase(t, 0.25, 0.7);
        return _board(
          context,
          tiles: [
            ..._still({7, 8}),
            _tile(7, (2, 1), (2, 0), p),
            _tile(8, (2, 2), (2, 1), p),
          ],
          showFinger: t < 0.9,
          press: 0.6,
          finger: (cell, gap) => Offset.lerp(
            demoCellCenter(2, 2, cell, gap),
            demoCellCenter(2, 1, cell, gap),
            p,
          )!,
        );
      },
    ),
    TutorialStep(
      title: 'Chiffres ou dégradé',
      text:
          'En mode Chiffres, suis les numéros. En mode Dégradé, les '
          'couleurs te guident : la grille rangée forme un dégradé continu.',
      restAt: 0.5,
      demo: (context, t) {
        final solved = demoPhase(t, 0.3, 0.7);
        List<_Tile> tiles() => [
          ..._still({7, 8}),
          _tile(7, (2, 1), (2, 0), solved),
          _tile(8, (2, 2), (2, 1), solved),
        ];
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _board(context, tiles: tiles(), width: 100),
            const SizedBox(width: 16),
            _board(context, tiles: tiles(), width: 100, gradient: true),
          ],
        );
      },
    ),
    TutorialStep(
      title: 'Annuler et indice',
      text:
          'Le compteur de coups n’est là que pour info, sans chrono. '
          'Annuler revient en arrière, l’indice entoure la tuile à bouger.',
      restAt: 0.6,
      demo: (context, t) => _board(
        context,
        tiles: [
          ..._still({6, 8}),
          (n: 8, r: 2, c: 1),
          (n: 6, r: 2, c: 2),
        ],
        hinted: 6,
        hintAmount: demoPulse(t, 0.15, 0.85),
      ),
    ),
  ],
);
