import 'package:material_ui/material_ui.dart';

import '../../../core/progress/game_kind.dart';
import '../../../core/tutorial/demo_kit.dart';
import '../../../core/tutorial/game_tutorial.dart';

/// Directions comme dans le moteur : 0 nord, 1 est, 2 sud, 3 ouest.
const _steps = [(-1, 0), (0, 1), (1, 0), (0, -1)];
const _icons = [
  Icons.arrow_upward_rounded,
  Icons.arrow_forward_rounded,
  Icons.arrow_downward_rounded,
  Icons.arrow_back_rounded,
];

/// Une flèche de démo : cases (pointe en premier), direction, progression de
/// sortie (0 sur le plateau, 1 sortie), secousse en pixels et teinte.
class _Piece {
  const _Piece(
    this.cells,
    this.dir, {
    this.exit = 0,
    this.shake = 0,
    this.tint,
  });

  final List<(int, int)> cells;
  final int dir;
  final double exit;
  final double shake;
  final Color? tint;
}

const _n = 4;

/// Plateau 4×4 : les flèches glissent dans l'axe de leur pointe.
Widget _board(
  BuildContext context,
  List<_Piece> pieces, {
  Color? Function(int r, int c)? ground,
  Widget Function(double cell, double gap)? extra,
}) {
  final colors = DemoColors.of(context);
  return SizedBox(
    width: 150,
    child: DemoGrid(
      rows: _n,
      cols: _n,
      cellColor: (r, c) => ground?.call(r, c) ?? colors.cell,
      overlay: (cell, gap) {
        final base = GameKind.arrows.color;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            for (final p in pieces)
              if (p.exit < 1)
                for (var i = 0; i < p.cells.length; i++)
                  () {
                    final (r, c) = p.cells[i];
                    final (dr, dc) = _steps[p.dir];
                    final (hr, hc) = p.cells.first;
                    // Distance jusqu'à ce que tout le corps ait quitté la grille.
                    final toEdge = switch (p.dir) {
                      0 => hr + 1,
                      1 => _n - hc,
                      2 => _n - hr,
                      _ => hc + 1,
                    };
                    final run = (toEdge + p.cells.length) * (cell + gap);
                    final slide = Curves.easeIn.transform(p.exit) * run;
                    return Positioned(
                      left: c * (cell + gap) + dc * slide + p.shake,
                      top: r * (cell + gap) + dr * slide,
                      width: cell,
                      height: cell,
                      child: Opacity(
                        opacity: (1 - p.exit * 1.3).clamp(0.0, 1.0),
                        child: DemoCell(
                          color: p.tint ?? base,
                          child: i == 0
                              ? Icon(
                                  _icons[p.dir],
                                  size: cell * 0.6,
                                  color: Colors.white,
                                )
                              : null,
                        ),
                      ),
                    );
                  }(),
            if (extra != null) extra(cell, gap),
          ],
        );
      },
    ),
  );
}

GameTutorial arrowsTutorial() => GameTutorial(
  loop: const Duration(milliseconds: 4200),
  steps: [
    TutorialStep(
      title: 'Vider le plateau',
      text:
          'Chaque flèche pointe dans une direction. Le but : toutes les faire '
          'glisser hors du plateau.',
      restAt: 0.1,
      demo: (context, t) => _board(context, [
        _Piece([(0, 2), (0, 1)], 1, exit: demoPhase(t, 0.3, 0.5)),
        _Piece([(3, 3), (2, 3)], 2, exit: demoPhase(t, 0.45, 0.65)),
        _Piece([(1, 0), (2, 0)], 0, exit: demoPhase(t, 0.6, 0.8)),
        const _Piece([(3, 1), (3, 0)], 1),
      ]),
    ),
    TutorialStep(
      title: 'Touche une flèche libre',
      text:
          'Touche une flèche : si rien ne se trouve devant sa pointe, elle '
          'glisse dehors, corps compris.',
      restAt: 0.3,
      demo: (context, t) => _board(
        context,
        [
          _Piece([(1, 2), (1, 1), (1, 0)], 1, exit: demoPhase(t, 0.4, 0.7)),
          const _Piece([(3, 2), (2, 2)], 2),
        ],
        extra: (cell, gap) => Stack(
          children: [
            DemoFingerAt(
              at: demoCellCenter(1, 1, cell, gap),
              press: demoPhase(t, 0.2, 0.4),
              visible: t < 0.75,
            ),
          ],
        ),
      ),
    ),
    TutorialStep(
      title: 'Regarde devant la pointe',
      text:
          'Seule la route devant la pointe compte, jusqu’au bord. Si une autre '
          'flèche s’y trouve, elle est bloquée.',
      restAt: 0.55,
      demo: (context, t) {
        final colors = DemoColors.of(context);
        final err = Theme.of(context).colorScheme.error;
        final hit = demoPhase(t, 0.3, 0.4);
        final wobble = demoPulse(t, 0.4, 0.65);
        final shake = (wobble * 6) * ((t * 40).floor().isEven ? 1 : -1);
        return _board(
          context,
          [
            _Piece(
              [(1, 1), (1, 0)],
              1,
              shake: shake,
              tint: hit > 0.5 ? err : null,
            ),
            const _Piece([(0, 3), (1, 3)], 0),
          ],
          ground: (r, c) => r == 1 && c == 2 ? colors.accentSoft : null,
          extra: (cell, gap) => Stack(
            children: [
              DemoFingerAt(
                at: demoCellCenter(1, 1, cell, gap),
                press: demoPhase(t, 0.2, 0.4),
                visible: t < 0.8,
              ),
            ],
          ),
        );
      },
    ),
    TutorialStep(
      title: 'Libère dans l’ordre',
      text:
          'Retire d’abord la flèche qui gêne, puis celle qu’elle bloquait. '
          'Chaque départ libère un peu plus la route.',
      restAt: 0.5,
      demo: (context, t) => _board(
        context,
        [
          _Piece([(1, 1), (1, 0)], 1, exit: demoPhase(t, 0.65, 0.9)),
          _Piece([(0, 3), (1, 3)], 0, exit: demoPhase(t, 0.3, 0.55)),
        ],
        extra: (cell, gap) {
          final second = t >= 0.55;
          return Stack(
            children: [
              DemoFingerAt(
                at: second
                    ? demoCellCenter(1, 1, cell, gap)
                    : demoCellCenter(0, 3, cell, gap),
                press: second
                    ? demoPhase(t, 0.55, 0.65)
                    : demoPhase(t, 0.15, 0.3),
                visible: t > 0.1 && t < 0.7,
              ),
            ],
          );
        },
      ),
    ),
    const TutorialStep(
      title: 'Vies, indice et relief',
      text:
          'Une flèche bloquée touchée coûte une vie sur cinq. L’indice t’en '
          'montre une libre. En relief 3D, la règle reste la même.',
    ),
  ],
);
