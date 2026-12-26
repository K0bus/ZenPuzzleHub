import 'package:material_ui/material_ui.dart';

import '../../../core/progress/game_kind.dart';
import '../../../core/tutorial/demo_kit.dart';
import '../../../core/tutorial/game_tutorial.dart';

const _tile = 46.0;

/// Une tuile de démo : [face] affichée à la position [x] (en pas de tuile),
/// [scale] 1 = visible, 0 = retirée ; [state] : 0 normale, 1 libre (liseré),
/// 2 sélectionnée (aplat), 3 bloquée (atténuée).
class _T {
  const _T(this.face, this.x, {this.y = 0, this.scale = 1, this.state = 0});

  final String face;
  final double x;
  final double y;
  final double scale;
  final int state;
}

Offset _center(double x, double y, double gap) =>
    Offset(x * (_tile + gap) + _tile / 2, y * (_tile + gap) + _tile / 2);

Widget _board(
  BuildContext context, {
  required List<_T> tiles,
  required double cols,
  double rows = 1,
  double gap = 10,
  Offset? finger,
  double press = 0,
}) {
  final c = DemoColors.of(context);
  final color = GameKind.mahjong.color;
  return SizedBox(
    width: cols * (_tile + gap) - gap,
    height: rows * (_tile + gap) - gap,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        for (final t in tiles)
          if (t.scale > 0.01)
            Positioned(
              left: t.x * (_tile + gap),
              top: t.y * (_tile + gap),
              width: _tile,
              height: _tile,
              child: Transform.scale(
                scale: t.scale,
                child: DemoCell(
                  color: switch (t.state) {
                    2 => color.withValues(alpha: 0.45),
                    3 => c.cell.withValues(alpha: 0.5),
                    _ => c.cell,
                  },
                  borderColor: t.state == 1 || t.state == 2 ? color : null,
                  child: DemoLabel(
                    t.face,
                    size: 22,
                    color: t.state == 3 ? c.muted.withAlpha(140) : null,
                  ),
                ),
              ),
            ),
        if (finger != null)
          DemoFingerAt(at: finger, press: press, size: 30, visible: true),
      ],
    ),
  );
}

GameTutorial mahjongTutorial() => GameTutorial(
  loop: const Duration(milliseconds: 4000),
  steps: [
    TutorialStep(
      title: 'Retire les paires',
      text:
          'Associe deux tuiles identiques pour les retirer. Le but : vider '
          'tout le plateau, sans chrono.',
      restAt: 0.4,
      demo: (context, t) {
        final a = 1 - demoPhase(t, 0.3, 0.45);
        final b = 1 - demoPhase(t, 0.6, 0.75);
        return _board(
          context,
          cols: 2,
          rows: 2,
          tiles: [
            _T('●', 0, scale: a),
            _T('▲', 1, scale: b),
            _T('▲', 0, y: 1, scale: b),
            _T('●', 1, y: 1, scale: a),
          ],
        );
      },
    ),
    TutorialStep(
      title: 'Libre ou bloquée',
      text:
          'Une tuile est libre si rien ne la couvre et si un côté, gauche '
          'ou droit, est dégagé. Une tuile serrée des deux côtés est bloquée.',
      restAt: 0.8,
      demo: (context, t) {
        final gone = demoPhase(t, 0.45, 0.6);
        final opened = gone > 0.9;
        return _board(
          context,
          cols: 3,
          gap: 4,
          tiles: [
            _T('●', 0, scale: 1 - gone, state: 1),
            _T('▲', 1, state: opened ? 1 : 3),
            _T('■', 2, state: 1),
          ],
        );
      },
    ),
    TutorialStep(
      title: 'Touche deux tuiles',
      text:
          'Touche une tuile libre, puis une autre qui lui ressemble. Si '
          'elles sont identiques, la paire disparaît.',
      restAt: 0.5,
      demo: (context, t) {
        final first = demoPhase(t, 0.15, 0.25) > 0.5;
        final second = demoPhase(t, 0.45, 0.55) > 0.5;
        final gone = demoPhase(t, 0.6, 0.75);
        const gap = 10.0;
        Offset at(double x) => _center(x, 0, gap);
        final pos = t < 0.4
            ? demoLerp(at(0), at(0), t, 0.1, 0.2)
            : demoLerp(at(0), at(3), t, 0.3, 0.45);
        return _board(
          context,
          cols: 4,
          tiles: [
            _T('●', 0, scale: 1 - gone, state: first ? 2 : 1),
            _T('▲', 1, state: 1),
            _T('■', 2, state: 1),
            _T('●', 3, scale: 1 - gone, state: second ? 2 : 1),
          ],
          finger: t < 0.65 ? pos : null,
          press: first && !second ? 0.2 : (t > 0.4 && t < 0.6 ? 0.8 : 0.5),
        );
      },
    ),
    TutorialStep(
      title: 'Indice et mélange',
      text:
          'Un doute ? L’indice éclaire une paire possible. Si plus rien '
          'ne bouge, Mélanger redistribue les tuiles, au prix d’une vie.',
      restAt: 0.5,
      demo: (context, t) {
        final p = demoPulse(t, 0.15, 0.55);
        final sh = demoPhase(t, 0.6, 0.85);
        final faces = sh > 0.5 ? ['■', '●', '▲', '●'] : ['●', '▲', '■', '●'];
        return _board(
          context,
          cols: 4,
          tiles:
              [
                for (var i = 0; i < 4; i++)
                  _T(
                    faces[i],
                    i.toDouble(),
                    scale:
                        1 + (sh > 0 && sh < 1 ? 0.12 * demoPulse(sh, 0, 1) : 0),
                    state: sh > 0 ? 0 : (i == 0 || i == 3 ? 1 : 0),
                  ),
              ].map((e) {
                // Respiration douce des tuiles de l'indice.
                final hinted = sh == 0 && (e.x == 0 || e.x == 3);
                return hinted
                    ? _T(e.face, e.x, scale: 1 + 0.08 * p, state: 2)
                    : e;
              }).toList(),
        );
      },
    ),
    TutorialStep(
      title: 'Vide les piles hautes',
      text:
          'Commence par les tuiles empilées : elles en cachent d’autres. '
          'Sur certains plateaux, un tapis fait glisser une rangée à chaque '
          'paire.',
      restAt: 0.9,
      demo: (context, t) {
        // Une rangée glisse d'un cran vers la droite.
        final s = demoPhase(t, 0.35, 0.7);
        return _board(
          context,
          cols: 4,
          gap: 4,
          tiles: [
            _T('▲', 0 + s),
            _T('●', 1 + s),
            _T('■', 2 + s),
            _T('▲', 3, scale: 1 - s),
            _T('●', 0, scale: s, state: 1),
          ],
        );
      },
    ),
  ],
);
