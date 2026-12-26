import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/tutorial/demo_kit.dart';
import '../../../core/tutorial/game_tutorial.dart';

const double _side = 150;
const double _step = 50;
const double _radius = 17;

/// Centre de l'île de coordonnées ([x], [y]) sur la grille 3×3 de la démo.
Offset _pos(int x, int y) => Offset(25 + _step * x, 25 + _step * y);

/// Île de démo : coordonnées et nombre de ponts attendus.
typedef _Isle = (int x, int y, int n);

/// Pont de démo : indices des deux îles et nombre de ponts (fractionnaire
/// pendant l'animation : 0 → 1 → 2).
typedef _Bridge = (int a, int b, double count);

class _BridgePainter extends CustomPainter {
  _BridgePainter({
    required this.isles,
    required this.bridges,
    required this.color,
    this.ghost,
    this.ghostColor,
    this.ghostAlpha = 0,
  });

  final List<_Isle> isles;
  final List<_Bridge> bridges;
  final Color color;
  final (int, int)? ghost;
  final Color? ghostColor;
  final double ghostAlpha;

  Offset _at(int i) => _pos(isles[i].$1, isles[i].$2);

  @override
  void paint(Canvas canvas, Size size) {
    for (final (a, b, count) in bridges) {
      if (count <= 0) continue;
      final pa = _at(a);
      final pb = _at(b);
      final dir = (pb - pa) / (pb - pa).distance;
      final normal = Offset(-dir.dy, dir.dx);
      final spread = count > 1 ? 4.0 * (count - 1).clamp(0.0, 1.0) : 0.0;
      final first = Paint()
        ..color = color.withValues(alpha: count.clamp(0.0, 1.0))
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(pa + normal * -spread, pb + normal * -spread, first);
      if (count > 1) {
        canvas.drawLine(pa + normal * spread, pb + normal * spread, first);
      }
    }
    if (ghost != null && ghostAlpha > 0) {
      canvas.drawLine(
        _at(ghost!.$1),
        _at(ghost!.$2),
        Paint()
          ..color = (ghostColor ?? color).withValues(alpha: ghostAlpha)
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_BridgePainter old) => true;
}

/// Plateau de démo : îles (vertes quand leur compte est bon), ponts, doigt
/// facultatif, anneaux d'indice et pont refusé ([ghost]).
Widget _board(
  BuildContext context, {
  required List<_Isle> isles,
  required List<_Bridge> bridges,
  Offset? finger,
  double press = 0,
  Set<int> rings = const {},
  double ringPulse = 0,
  (int, int)? ghost,
  double ghostAlpha = 0,
}) {
  final c = DemoColors.of(context);
  final degree = List.filled(isles.length, 0.0);
  for (final (a, b, count) in bridges) {
    degree[a] += count;
    degree[b] += count;
  }
  return SizedBox(
    width: _side,
    height: _side,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: _BridgePainter(
              isles: isles,
              bridges: bridges,
              color: c.muted,
              ghost: ghost,
              ghostColor: ZenColors.error,
              ghostAlpha: ghostAlpha,
            ),
          ),
        ),
        for (var i = 0; i < isles.length; i++)
          Positioned(
            left: _pos(isles[i].$1, isles[i].$2).dx - _radius,
            top: _pos(isles[i].$1, isles[i].$2).dy - _radius,
            width: _radius * 2,
            height: _radius * 2,
            child: Builder(
              builder: (context) {
                final done = (degree[i] - isles[i].$3).abs() < 0.01;
                return DemoCell(
                  radius: _radius,
                  color: done ? ZenColors.jade : c.cell,
                  borderColor: rings.contains(i)
                      ? ZenColors.amber.withValues(alpha: ringPulse)
                      : (done ? ZenColors.jade : c.muted),
                  child: DemoLabel(
                    '${isles[i].$3}',
                    size: 18,
                    color: done ? const Color(0xFF04140F) : c.ink,
                  ),
                );
              },
            ),
          ),
        if (finger != null) DemoFingerAt(at: finger, press: press, size: 30),
      ],
    ),
  );
}

/// Appui qui monte de 0 à 1 pendant [len] après chaque instant de [times].
double _tapPress(double t, List<double> times, [double len = 0.14]) {
  for (final s in times) {
    if (t >= s && t < s + len) return (t - s) / len;
  }
  return 0;
}

GameTutorial hashiTutorial() => GameTutorial(
  loop: const Duration(milliseconds: 4000),
  steps: [
    TutorialStep(
      title: 'Relier toutes les îles',
      text:
          'Trace des ponts droits pour que toutes les îles forment un seul '
          'réseau : on doit pouvoir aller de n’importe quelle île à une autre.',
      restAt: 0.9,
      demo: (context, t) {
        const isles = <_Isle>[(0, 0, 3), (2, 0, 3), (0, 2, 1), (2, 2, 1)];
        return _board(
          context,
          isles: isles,
          bridges: [
            (0, 1, demoPhase(t, 0.1, 0.4) * 2),
            (0, 2, demoPhase(t, 0.4, 0.55)),
            (1, 3, demoPhase(t, 0.55, 0.7)),
          ],
        );
      },
    ),
    TutorialStep(
      title: 'Le nombre dicte les ponts',
      text:
          'Le chiffre d’une île est son nombre de ponts. Quand le compte est '
          'bon, l’île devient verte.',
      restAt: 0.9,
      demo: (context, t) {
        const isles = <_Isle>[(0, 1, 1), (1, 1, 3), (2, 1, 2)];
        return _board(
          context,
          isles: isles,
          bridges: [
            (0, 1, demoPhase(t, 0.15, 0.35)),
            (1, 2, demoPhase(t, 0.45, 0.75) * 2),
          ],
        );
      },
    ),
    TutorialStep(
      title: 'Touche ou glisse',
      text:
          'Glisse d’une île à sa voisine, ou touche l’une puis l’autre : '
          'un pont, deux, puis plus aucun. Un pont double se tape encore une '
          'fois pour l’enlever.',
      restAt: 0.55,
      demo: (context, t) {
        const isles = <_Isle>[(0, 1, 2), (2, 1, 2)];
        final a = _pos(0, 1);
        final b = _pos(2, 1);
        final drag = demoPhase(t, 0.1, 0.35);
        final count =
            demoPhase(t, 0.3, 0.38) +
            demoPhase(t, 0.55, 0.65) -
            2 * demoPhase(t, 0.85, 0.95);
        final midTap = _tapPress(t, [0.52, 0.82]);
        return _board(
          context,
          isles: isles,
          bridges: [(0, 1, count)],
          finger: t < 0.45 ? Offset.lerp(a, b, drag)! : Offset.lerp(a, b, 0.5)!,
          press: t < 0.45 ? 0.5 : midTap,
        );
      },
    ),
    TutorialStep(
      title: 'Jamais de croisement',
      text:
          'Un pont ne peut pas en traverser un autre. Si le passage est '
          'barré, le pont est refusé : choisis une autre route.',
      restAt: 0.5,
      demo: (context, t) {
        const isles = <_Isle>[(1, 0, 1), (1, 2, 1), (0, 1, 1), (2, 1, 1)];
        final shake = demoPulse(t, 0.3, 0.7);
        return _board(
          context,
          isles: isles,
          bridges: const [(2, 3, 1)],
          ghost: (0, 1),
          ghostAlpha: shake,
          finger: Offset.lerp(_pos(1, 0), _pos(1, 2), demoPhase(t, 0.1, 0.4))!,
          press: 0.5,
        );
      },
    ),
    TutorialStep(
      title: 'Indice et annulation',
      text:
          'Un doute ? L’indice entoure deux îles à relier, ou à délier si un '
          'pont est de trop. Annuler défait le dernier pont posé.',
      restAt: 0.5,
      demo: (context, t) {
        const isles = <_Isle>[(0, 1, 2), (2, 1, 2)];
        return _board(
          context,
          isles: isles,
          bridges: const [],
          rings: const {0, 1},
          ringPulse: 0.3 + 0.7 * demoPulse(t, 0.15, 0.85),
        );
      },
    ),
  ],
);
