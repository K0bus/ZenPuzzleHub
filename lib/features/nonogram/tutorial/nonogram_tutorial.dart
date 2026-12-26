import 'package:material_ui/material_ui.dart';

import '../../../core/progress/game_kind.dart';
import '../../../core/tutorial/demo_kit.dart';
import '../../../core/tutorial/game_tutorial.dart';

/// Solution 4×4 de la démo (true = case pleine).
const _solution = [
  [true, true, false, false],
  [false, true, true, true],
  [false, false, true, false],
  [true, false, true, true],
];
const _rowClues = [
  [2],
  [3],
  [1],
  [1, 2],
];
const _colClues = [
  [1, 1],
  [2],
  [3],
  [1, 1],
];

const double _gridW = 120;
const double _gap = 4;
const double _cell = (_gridW - 3 * _gap) / 4;
const double _left = 34;
const double _top = 50;

Offset _center(int r, int c) =>
    Offset(_left, _top) + demoCellCenter(r, c, _cell, _gap);

/// Plateau 4×4 avec indices en bordure.
///
/// [fill] : case → remplissage 0..1 ; [cross] : case → croix 0..1 ;
/// [doneRows] / [doneCols] : 0..1 de grisé des indices ; [pulseRow] /
/// [pulseCol] : indice mis en valeur.
Widget _board(
  BuildContext context, {
  double Function(int r, int c)? fill,
  double Function(int r, int c)? cross,
  Map<int, double> doneRows = const {},
  Map<int, double> doneCols = const {},
  int? pulseRow,
  int? pulseCol,
  double pulse = 0,
  Offset? finger,
  double press = 0,
}) {
  final c = DemoColors.of(context);
  final color = GameKind.nonogram.color;
  Color clueColor(double done, double pulseAmount) {
    final base = Color.lerp(c.ink, color, pulseAmount)!;
    return Color.lerp(base, c.muted.withValues(alpha: 0.35), done)!;
  }

  return SizedBox(
    width: _left + _gridW,
    height: _top + _gridW,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: _left,
          top: _top,
          width: _gridW,
          height: _gridW,
          child: DemoGrid(
            rows: 4,
            cols: 4,
            gap: _gap,
            radius: 6,
            cellColor: (r, col) => Color.lerp(
              c.cell,
              color,
              (fill?.call(r, col) ?? 0).clamp(0.0, 1.0),
            ),
            cellChild: (r, col) {
              final x = cross?.call(r, col) ?? 0;
              if (x <= 0) return null;
              return Opacity(
                opacity: x.clamp(0.0, 1.0),
                child: DemoLabel('×', size: 20, color: c.muted),
              );
            },
          ),
        ),
        for (var r = 0; r < 4; r++)
          Positioned(
            left: 0,
            width: _left - 6,
            top: _top + r * (_cell + _gap),
            height: _cell,
            child: Align(
              alignment: Alignment.centerRight,
              child: DemoLabel(
                _rowClues[r].join(' '),
                size: 15,
                color: clueColor(doneRows[r] ?? 0, r == pulseRow ? pulse : 0),
              ),
            ),
          ),
        for (var col = 0; col < 4; col++)
          Positioned(
            left: _left + col * (_cell + _gap),
            width: _cell,
            top: 0,
            height: _top - 4,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final n in _colClues[col])
                    DemoLabel(
                      '$n',
                      size: 15,
                      color: clueColor(
                        doneCols[col] ?? 0,
                        col == pulseCol ? pulse : 0,
                      ),
                    ),
                ],
              ),
            ),
          ),
        if (finger != null) DemoFingerAt(at: finger, press: press, size: 26),
      ],
    ),
  );
}

GameTutorial nonogramTutorial() => GameTutorial(
  loop: const Duration(milliseconds: 4000),
  steps: [
    TutorialStep(
      title: 'Lire les nombres',
      text:
          'Chaque nombre en bordure est la longueur d’un bloc de cases '
          'pleines dans sa ligne ou sa colonne. « 1 2 » : un bloc de 1, puis '
          'un bloc de 2.',
      restAt: 0.6,
      demo: (context, t) {
        final p = demoPulse(t, 0.1, 0.5);
        final q = demoPulse(t, 0.5, 0.9);
        return _board(
          context,
          pulseRow: t < 0.5 ? 3 : null,
          pulseCol: t >= 0.5 ? 2 : null,
          pulse: t < 0.5 ? p : q,
          fill: (r, col) {
            if (t < 0.5) return r == 3 && _solution[3][col] ? p : 0;
            return col == 2 && _solution[r][2] ? q : 0;
          },
        );
      },
    ),
    TutorialStep(
      title: 'Touche ou glisse',
      text:
          'Touche une case pour la remplir. Pour en remplir plusieurs, '
          'laisse le doigt posé et glisse le long de la ligne.',
      restAt: 0.85,
      demo: (context, t) {
        final tap = demoPhase(t, 0.15, 0.22);
        final drag = demoPhase(t, 0.4, 0.8) * 2; // (1,1) → (1,3)
        final fingerOnTap = t < 0.3;
        final press = fingerOnTap ? ((t - 0.15) / 0.15).clamp(0.0, 1.0) : 0.5;
        return _board(
          context,
          fill: (r, col) {
            if (r == 0 && col == 0) return tap;
            if (r == 1 && col >= 1) {
              return (drag - (col - 1) + 0.5).clamp(0.0, 1.0);
            }
            return 0;
          },
          finger: fingerOnTap
              ? _center(0, 0)
              : (t < 0.4
                    ? Offset.lerp(
                        _center(0, 0),
                        _center(1, 1),
                        demoPhase(t, 0.3, 0.4),
                      )
                    : Offset.lerp(_center(1, 1), _center(1, 3), drag / 2)),
          press: press,
        );
      },
    ),
    TutorialStep(
      title: 'Marque les cases vides',
      text:
          'Une case sûre d’être vide ? Appui long dessus, ou active le bouton '
          'Croix puis touche-la. La croix évite de la remplir par erreur.',
      restAt: 0.85,
      demo: (context, t) {
        final hold = demoPhase(t, 0.2, 0.6);
        final pop = demoPhase(t, 0.6, 0.7);
        return _board(
          context,
          cross: (r, col) => (r == 0 && col == 2) ? pop : 0,
          finger: _center(0, 2),
          press: hold * 0.95,
        );
      },
    ),
    TutorialStep(
      title: 'Les indices se grisent',
      text:
          'Quand une ligne ou une colonne est complète, ses nombres '
          's’estompent : tu sais qu’elle est terminée.',
      restAt: 0.9,
      demo: (context, t) {
        final fillRow = demoPhase(t, 0.15, 0.6) * 3; // (1,1) → (1,3)
        final grey = demoPhase(t, 0.6, 0.8);
        return _board(
          context,
          fill: (r, col) => r == 1 && col >= 1
              ? (fillRow - (col - 1) + 0.5).clamp(0.0, 1.0)
              : 0,
          doneRows: {1: grey},
        );
      },
    ),
    TutorialStep(
      title: 'Déduis ligne par ligne',
      text:
          'Cherche d’abord les lignes qui laissent peu de jeu : un bloc de 3 '
          'dans 4 cases remplit forcément les deux du milieu.',
      restAt: 0.85,
      demo: (context, t) {
        final c = DemoColors.of(context);
        final color = GameKind.nonogram.color;
        final shift = demoPhase(t, 0.1, 0.35) - demoPhase(t, 0.35, 0.6);
        final sure = demoPhase(t, 0.6, 0.85);
        return SizedBox(
          width: 150,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DemoLabel('3', size: 18, color: c.ink),
              const SizedBox(height: 6),
              DemoGrid(
                rows: 1,
                cols: 4,
                cellColor: (r, col) {
                  final a = col < 3 ? 1.0 : 0.0; // bloc à gauche
                  final b = col > 0 ? 1.0 : 0.0; // bloc à droite
                  final blocks = Color.lerp(
                    c.cell,
                    color,
                    0.35 * (a + (b - a) * shift),
                  )!;
                  if (col == 1 || col == 2) {
                    return Color.lerp(blocks, color, sure);
                  }
                  return blocks;
                },
              ),
            ],
          ),
        );
      },
    ),
    TutorialStep(
      title: 'Indice et annulation',
      text:
          'Bloqué ? L’indice repère une case sûre, ou une case marquée à '
          'tort. Annuler défait ton dernier geste.',
      restAt: 0.5,
      demo: (context, t) {
        final p = demoPulse(t, 0.15, 0.85);
        return _board(
          context,
          fill: (r, col) => r == 2 && col == 2 ? p : 0,
          finger: null,
        );
      },
    ),
  ],
);
