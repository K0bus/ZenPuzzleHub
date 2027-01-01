import 'package:material_ui/material_ui.dart';

import '../../../core/progress/game_kind.dart';
import '../../../core/tutorial/demo_kit.dart';
import '../../../core/tutorial/game_tutorial.dart';

/// Valeurs de la grille 3×3 de démonstration (ligne par ligne).
const _values = [4, 2, 3, 1, 5, 2, 3, 1, 4];

/// Cibles : lignes puis colonnes.
const _rowTargets = [7, 7, 4];
const _colTargets = [7, 6, 5];

const _onJade = Color(0xFF04140F);

/// Plateau 4×4 : cibles en haut et à gauche, grille 3×3 au centre.
///
/// [removed] : cases retirées ; [kept] : cases gardées (liseré) ;
/// [errorCell] : case en erreur (0..1) ; [locked] : lignes verrouillées
/// (0..2 = lignes, 3..5 = colonnes) ; [showSums] : somme réelle sous la cible.
Widget _board(
  BuildContext context, {
  Set<int> removed = const {},
  Set<int> kept = const {},
  int? errorCell,
  double error = 0,
  Set<int> locked = const {},
  bool showSums = true,
  Widget Function(double cell, double gap)? overlay,
}) {
  final c = DemoColors.of(context);
  final color = GameKind.numberSum.color;

  int sumOf(List<int> cells) => cells
      .where((i) => !removed.contains(i))
      .fold(0, (a, i) => a + _values[i]);
  int rowSum(int r) => sumOf([for (var k = 0; k < 3; k++) r * 3 + k]);
  int colSum(int k) => sumOf([for (var r = 0; r < 3; r++) r * 3 + k]);

  Widget target(int line, int target, int current) {
    final done = current == target;
    final isLocked = locked.contains(line);
    return DemoCell(
      radius: 20,
      color: done ? color : c.cell,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DemoLabel('$target', size: 16, color: done ? _onJade : c.ink),
            if (isLocked)
              const Icon(Icons.lock_rounded, size: 12, color: _onJade)
            else if (showSums)
              DemoLabel(
                '$current',
                size: 11,
                color: done
                    ? _onJade.withValues(alpha: 0.75)
                    : current < target
                    ? const Color(0xFFD9534F)
                    : c.muted,
              ),
          ],
        ),
      ),
    );
  }

  return SizedBox(
    width: 190,
    child: DemoGrid(
      rows: 4,
      cols: 4,
      gap: 5,
      cellColor: (r, col) {
        if (r == 0 || col == 0) return Colors.transparent;
        final i = (r - 1) * 3 + (col - 1);
        if (removed.contains(i)) return Colors.transparent;
        if (i == errorCell) {
          return Color.lerp(
            c.cell,
            const Color(0xFFD9534F).withValues(alpha: 0.45),
            error,
          );
        }
        return c.cell;
      },
      cellChild: (r, col) {
        if (r == 0 && col == 0) return null;
        if (r == 0) {
          return target(2 + col, _colTargets[col - 1], colSum(col - 1));
        }
        if (col == 0) return target(r - 1, _rowTargets[r - 1], rowSum(r - 1));
        final i = (r - 1) * 3 + (col - 1);
        final gone = removed.contains(i);
        final lockedCell =
            locked.contains(r - 1) || locked.contains(3 + col - 1);
        return Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: kept.contains(i)
                  ? color
                  : gone
                  ? c.line
                  : Colors.transparent,
              width: 2,
            ),
          ),
          child: DemoLabel(
            '${_values[i]}',
            size: gone ? 12 : 18,
            color: gone
                ? c.muted.withValues(alpha: 0.4)
                : c.ink.withValues(alpha: lockedCell ? 0.6 : 1),
          ),
        );
      },
      overlay: overlay,
    ),
  );
}

Widget _finger(
  int row,
  int col,
  double cell,
  double gap,
  double press, {
  bool visible = true,
}) => DemoFingerAt(
  at: demoCellCenter(row, col, cell, gap),
  press: press,
  size: 30,
  visible: visible,
);

GameTutorial numberSumTutorial() => GameTutorial(
  loop: const Duration(milliseconds: 4000),
  steps: [
    TutorialStep(
      title: 'Retire le superflu',
      text:
          'Garde des cases pour que chaque ligne et chaque colonne '
          'fasse la somme indiquée sur son bord.',
      restAt: 0.9,
      demo: (context, t) {
        final removed = {
          if (demoPhase(t, 0.2, 0.3) > 0.5) 1,
          if (demoPhase(t, 0.4, 0.5) > 0.5) 3,
          if (demoPhase(t, 0.6, 0.7) > 0.5) 8,
        };
        return _board(context, removed: removed, showSums: false);
      },
    ),
    TutorialStep(
      title: 'Retirer ou garder',
      text:
          'Touche une case pour la retirer. Un appui long fait '
          'l’inverse : il la garde, entourée de vert.',
      restAt: 0.9,
      demo: (context, t) {
        final removed = {if (demoPhase(t, 0.25, 0.35) > 0.5) 1};
        final kept = {if (demoPhase(t, 0.7, 0.8) > 0.5) 4};
        final onFirst = t < 0.5;
        return _board(
          context,
          removed: removed,
          kept: kept,
          showSums: false,
          overlay: (cell, gap) => Stack(
            children: [
              _finger(
                onFirst ? 1 : 2,
                onFirst ? 2 : 2,
                cell,
                gap,
                onFirst ? demoPulse(t, 0.2, 0.4) : demoPulse(t, 0.6, 0.9),
                visible: t > 0.1 && t < 0.95,
              ),
            ],
          ),
        );
      },
    ),
    TutorialStep(
      title: 'La somme réelle',
      text:
          'Sous chaque cible, un petit chiffre montre la somme de ce qui '
          'reste. Quand il est égal à la cible, elle devient verte.',
      restAt: 0.85,
      demo: (context, t) {
        final removed = {if (demoPhase(t, 0.35, 0.45) > 0.5) 1};
        return _board(
          context,
          removed: removed,
          overlay: (cell, gap) => Stack(
            children: [
              _finger(
                1,
                2,
                cell,
                gap,
                demoPulse(t, 0.3, 0.5),
                visible: t > 0.15 && t < 0.6,
              ),
            ],
          ),
        );
      },
    ),
    TutorialStep(
      title: 'Verrouiller une ligne',
      text:
          'Touche une cible verte pour verrouiller sa ligne : ses cases '
          'sont figées. Touche-la encore pour la libérer.',
      restAt: 0.45,
      demo: (context, t) {
        final locked = <int>{if (t > 0.3 && t < 0.75) 0};
        final press = t < 0.55
            ? demoPulse(t, 0.2, 0.4)
            : demoPulse(t, 0.6, 0.75);
        return _board(
          context,
          removed: const {1, 3, 8},
          locked: locked,
          overlay: (cell, gap) => Stack(
            children: [
              _finger(1, 0, cell, gap, press, visible: t > 0.1 && t < 0.85),
            ],
          ),
        );
      },
    ),
    TutorialStep(
      title: 'Une erreur, une vie',
      text:
          'Retirer une case indispensable, ou garder une case de trop, '
          'coûte une vie sur six. Prends ton temps, l’indice est là.',
      restAt: 0.45,
      demo: (context, t) {
        final err = demoPulse(t, 0.3, 0.8);
        return _board(
          context,
          errorCell: 0,
          error: err,
          overlay: (cell, gap) => Stack(
            children: [
              _finger(
                1,
                1,
                cell,
                gap,
                demoPulse(t, 0.2, 0.4),
                visible: t > 0.1 && t < 0.6,
              ),
            ],
          ),
        );
      },
    ),
  ],
);
