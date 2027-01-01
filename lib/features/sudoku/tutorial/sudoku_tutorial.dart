import 'package:material_ui/material_ui.dart';

import '../../../core/progress/game_kind.dart';
import '../../../core/tutorial/demo_kit.dart';
import '../../../core/tutorial/game_tutorial.dart';

/// Solution de la mini-grille 4×4 (zones 2×2) utilisée par les démos.
const _sol = [
  [1, 2, 3, 4],
  [3, 4, 1, 2],
  [2, 1, 4, 3],
  [4, 3, 2, 1],
];

const _gridWidth = 128.0;

/// Mini-grille 4×4 : [shown] décide du chiffre visible (0 = vide), [tint] de
/// la teinte d'une case, [overlay] ajoute doigt et autres.
Widget _board(
  BuildContext context, {
  required int Function(int r, int c) shown,
  Color? Function(int r, int c)? tint,
  Color? Function(int r, int c)? ink,
  Widget? Function(int r, int c)? extra,
  Widget Function(double cell, double gap)? overlay,
}) {
  final c = DemoColors.of(context);
  return SizedBox(
    width: _gridWidth,
    child: DemoGrid(
      rows: 4,
      cols: 4,
      gap: 3,
      radius: 6,
      cellColor: (r, col) => tint?.call(r, col) ?? c.cell,
      cellChild: (r, col) {
        final e = extra?.call(r, col);
        if (e != null) return e;
        final v = shown(r, col);
        if (v == 0) return null;
        return DemoLabel('$v', size: 16, color: ink?.call(r, col));
      },
      overlay: overlay,
    ),
  );
}

Color _soft(Color base, double a) => base.withValues(alpha: a);

/// Rangée de touches 1–4 sous la grille ; [pressed] est la touche enfoncée.
Widget _keys(BuildContext context, {int? pressed, double w = _gridWidth}) {
  final c = DemoColors.of(context);
  return SizedBox(
    width: w,
    height: 28,
    child: Row(
      children: [
        for (var d = 1; d <= 4; d++) ...[
          if (d > 1) const SizedBox(width: 3),
          Expanded(
            child: DemoCell(
              color: pressed == d ? c.accentSoft : c.cell,
              radius: 8,
              borderColor: pressed == d ? c.accent : null,
              child: DemoLabel('$d', size: 14),
            ),
          ),
        ],
      ],
    ),
  );
}

GameTutorial sudokuTutorial() {
  final game = GameKind.sudoku.color;
  return GameTutorial(
    loop: const Duration(milliseconds: 3600),
    steps: [
      // 1. Le but : chaque chiffre une fois par ligne, colonne, zone.
      TutorialStep(
        title: 'Remplir la grille',
        text:
            'Chaque chiffre doit apparaître une seule fois dans chaque ligne, '
            'chaque colonne et chaque zone encadrée.',
        restAt: 0.5,
        demo: (context, t) {
          final line = demoPhase(t, 0.05, 0.2);
          final col = demoPhase(t, 0.35, 0.5);
          final zone = demoPhase(t, 0.65, 0.8);
          bool inRow(int r) => t < 0.33 && r == 0;
          bool inCol(int c) => t >= 0.33 && t < 0.63 && c == 3;
          bool inZone(int r, int c) => t >= 0.63 && r >= 2 && c < 2;
          final on =
              (line > 0 && t < 0.33) ||
              (col > 0 && t >= 0.33 && t < 0.63) ||
              (zone > 0 && t >= 0.63);
          return _board(
            context,
            shown: (r, c) => _sol[r][c],
            tint: (r, c) => on && (inRow(r) || inCol(c) || inZone(r, c))
                ? _soft(game, 0.4)
                : null,
          );
        },
      ),
      // 2. Sélectionner une case puis un chiffre au pavé.
      TutorialStep(
        title: 'Touche, puis choisis',
        text:
            'Touche une case vide, puis un chiffre du pavé. Le petit nombre '
            'dessous indique combien il en reste à placer.',
        restAt: 0.9,
        demo: (context, t) {
          final c = DemoColors.of(context);
          final selected = demoPhase(t, 0.15, 0.3) > 0.5;
          final placed = demoPhase(t, 0.62, 0.7) > 0.5;
          const cellSize = (_gridWidth - 9) / 4;
          const gap = 3.0;
          final fingerPos = t < 0.45
              ? demoCellCenter(0, 3, cellSize, gap)
              : Offset(
                  (_gridWidth - 9) / 4 * 3.5 + 9 + 1.5,
                  _gridWidth + 8 + 14,
                );
          final press = t < 0.45
              ? demoPhase(t, 0.15, 0.3)
              : demoPhase(t, 0.5, 0.65);
          // Un peu plus haut que le cadre : réduit d'un bloc.
          return FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(
              width: _gridWidth,
              height: _gridWidth + 8 + 28,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Column(
                    children: [
                      _board(
                        context,
                        shown: (r, col) => r == 0 && col == 3
                            ? (placed ? 4 : 0)
                            : (r == 0
                                  ? _sol[r][col]
                                  : (r + col) % 2 == 0
                                  ? _sol[r][col]
                                  : 0),
                        tint: (r, col) => r == 0 && col == 3 && selected
                            ? c.accentSoft
                            : null,
                        ink: (r, col) => r == 0 && col == 3 ? game : null,
                      ),
                      const SizedBox(height: 8),
                      _keys(
                        context,
                        pressed: demoPhase(t, 0.5, 0.65) > 0.4 && t < 0.85
                            ? 4
                            : null,
                      ),
                    ],
                  ),
                  DemoFingerAt(
                    at: fingerPos,
                    press: press,
                    size: 28,
                    visible: t > 0.08 && t < 0.8,
                  ),
                ],
              ),
            ),
          );
        },
      ),
      // 3. Erreur : un chiffre refusé coûte une vie.
      TutorialStep(
        title: 'Un chiffre refusé',
        text:
            'Si le chiffre ne va pas, la case le refuse et tu perds une vie. '
            "Pas de panique : regarde ce qu'il y a déjà dans la ligne.",
        restAt: 0.6,
        demo: (context, t) {
          final c = DemoColors.of(context);
          final err = c.scheme.error;
          final tried = demoPhase(t, 0.2, 0.3) > 0.5 && t < 0.8;
          return _board(
            context,
            // Ligne 0 : 1 2 3 _ ; on tente un « 2 » déjà présent.
            shown: (r, col) => r == 0 && col == 3
                ? (tried ? 2 : 0)
                : (r == 0 ? _sol[r][col] : 0),
            tint: (r, col) {
              if (!tried || r != 0) return null;
              if (col == 3) {
                return _soft(err, 0.25 + 0.2 * demoPulse(t, 0.3, 0.6));
              }
              if (col == 1) return _soft(err, 0.18);
              return null;
            },
            ink: (r, col) => r == 0 && col == 3 ? err : null,
          );
        },
      ),
      // 4. Notes au crayon.
      TutorialStep(
        title: 'Les notes au crayon',
        text:
            'Active « Notes » pour noter les chiffres possibles dans une '
            'case. Ils disparaissent quand tu poses un chiffre voisin.',
        restAt: 0.8,
        demo: (context, t) {
          final c = DemoColors.of(context);
          // Case (0,3) : candidats 3 et 4 → le 3 est posé en (0,2), reste 4.
          final noted = demoPhase(t, 0.15, 0.3);
          final cut = demoPhase(t, 0.55, 0.7) > 0.5;
          Widget pencil(List<int> ds) => Padding(
            padding: const EdgeInsets.all(2),
            child: Wrap(
              alignment: WrapAlignment.center,
              runAlignment: WrapAlignment.center,
              spacing: 2,
              children: [
                for (final d in ds)
                  Text(
                    '$d',
                    style: TextStyle(
                      fontSize: 10,
                      height: 1.1,
                      fontWeight: FontWeight.w700,
                      color: c.muted,
                    ),
                  ),
              ],
            ),
          );
          final placed = cut;
          return _board(
            context,
            shown: (r, col) => r == 0
                ? (col < 2 ? _sol[r][col] : (col == 2 && placed ? 3 : 0))
                : 0,
            ink: (r, col) => r == 0 && col == 2 ? game : null,
            extra: (r, col) {
              if (r != 0 || col < 2 || noted < 0.5) return null;
              if (col == 2 && placed) return null;
              if (col == 3) return pencil(cut ? [4] : [3, 4]);
              return pencil([3, 4]);
            },
            tint: (r, col) =>
                r == 0 && col == 2 && placed ? _soft(game, 0.3) : null,
          );
        },
      ),
      // 5. Variantes.
      TutorialStep(
        title: 'Formes, croix, cavalier',
        text:
            'Les variantes ajoutent une règle : zones irrégulières, '
            'diagonales qui comptent aussi, ou pas deux pareils à un saut '
            'de cavalier.',
        restAt: 0.5,
        demo: (context, t) {
          final diag = t < 0.5;
          // 0..0.5 : diagonale ; 0.5..1 : saut de cavalier depuis (0,0).
          return _board(
            context,
            shown: (r, c) => _sol[r][c],
            tint: (r, c) {
              if (diag) {
                final p = demoPhase(t, 0.05, 0.4);
                if (p > 0 && (r == c || r + c == 3)) return _soft(game, 0.4);
                return null;
              }
              final p = demoPhase(t, 0.55, 0.8);
              if (p <= 0) return null;
              if (r == 1 && c == 1) return _soft(game, 0.5);
              if ((r == 0 && c == 2) || (r == 2 && c == 0)) {
                return _soft(game, 0.4);
              }
              return null;
            },
          );
        },
      ),
      // 6. Déduction : une seule possibilité.
      TutorialStep(
        title: 'Chercher la seule option',
        text:
            "Repère une case où un seul chiffre est possible. Bloqué ? "
            "L'indice t'en montre une.",
        restAt: 0.8,
        demo: (context, t) {
          final c = DemoColors.of(context);
          // Case (2,2) vide : ligne 2 a 2,1,_,3 ; colonne 2 a 3,1,_,2 → 4.
          final look = demoPhase(t, 0.1, 0.4);
          final solved = demoPhase(t, 0.65, 0.75) > 0.5;
          bool peer(int r, int col) =>
              (r == 2 || col == 2) && !(r == 2 && col == 2);
          return _board(
            context,
            shown: (r, col) {
              if (r == 2 && col == 2) return solved ? 4 : 0;
              if (r == 2 || col == 2) return _sol[r][col];
              return 0;
            },
            tint: (r, col) {
              if (r == 2 && col == 2) {
                return solved ? _soft(game, 0.4) : c.accentSoft;
              }
              if (look > 0 && peer(r, col)) return _soft(game, 0.25 * look);
              return null;
            },
            ink: (r, col) => r == 2 && col == 2 ? game : null,
          );
        },
      ),
    ],
  );
}
