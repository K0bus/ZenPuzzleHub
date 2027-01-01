import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/tutorial/demo_kit.dart';
import '../../../core/tutorial/game_tutorial.dart';
import '../engine/parcels_engine.dart';

/// Une parcelle de démo : rectangle, couleur et opacité (0 = absente).
typedef _Plot = (Parcel, Color, double);

/// Petit jardin [rows]×[cols] : [numbers] (case → nombre) par-dessus les
/// parcelles [plots], doigt facultatif.
Widget _garden(
  BuildContext context, {
  required int rows,
  required int cols,
  Map<(int, int), int> numbers = const {},
  List<_Plot> plots = const [],
  Offset Function(double cell, double gap)? finger,
  double press = 0,
  double width = 150,
}) {
  final c = DemoColors.of(context);
  return SizedBox(
    width: width,
    child: DemoGrid(
      rows: rows,
      cols: cols,
      overlay: (cell, gap) => Stack(
        clipBehavior: Clip.none,
        children: [
          for (final (p, color, alpha) in plots)
            if (alpha > 0)
              Positioned(
                left: p.left * (cell + gap),
                top: p.top * (cell + gap),
                width: p.width * (cell + gap) - gap,
                height: p.height * (cell + gap) - gap,
                child: Opacity(
                  opacity: alpha,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: ZenColors.ink.withValues(alpha: 0.25),
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
              ),
          for (final MapEntry(key: (r, col), value: number) in numbers.entries)
            Positioned(
              left: col * (cell + gap),
              top: r * (cell + gap),
              width: cell,
              height: cell,
              child: Center(
                child: DemoLabel(
                  '$number',
                  color:
                      plots.any(
                        (p) =>
                            p.$3 > 0.5 &&
                            p.$2 != _plain(c) &&
                            p.$1.containsCell(r * cols + col, cols),
                      )
                      ? ZenColors.ink
                      : c.ink,
                ),
              ),
            ),
          if (finger != null)
            DemoFingerAt(at: finger(cell, gap), press: press, size: 28),
        ],
      ),
    ),
  );
}

/// Tracé dont la surface n'est pas encore la bonne.
Color _plain(DemoColors c) => Color.lerp(c.cell, c.ink, 0.25)!;

final _rose = ZenColors.regions[0];
final _water = ZenColors.regions[2];
final _sand = ZenColors.regions[3];
final _leaf = ZenColors.regions[7];

GameTutorial parcelsTutorial() => GameTutorial(
  loop: const Duration(milliseconds: 4000),
  steps: [
    TutorialStep(
      title: 'Découper le jardin',
      text:
          'Partage tout le jardin en rectangles. Chaque parcelle contient un '
          'seul nombre, qui compte ses cases.',
      demo: (context, t) => _garden(
        context,
        rows: 3,
        cols: 3,
        numbers: const {(0, 1): 3, (1, 0): 4, (2, 2): 2},
        plots: [
          (const Parcel(0, 0, 0, 2), _sand, demoPhase(t, 0.1, 0.25)),
          (const Parcel(1, 0, 2, 1), _water, demoPhase(t, 0.35, 0.5)),
          (const Parcel(1, 2, 2, 2), _rose, demoPhase(t, 0.6, 0.75)),
        ],
      ),
    ),
    TutorialStep(
      title: 'D’un coin à l’autre',
      text:
          'Pose le doigt sur un coin et glisse jusqu’au coin opposé. La '
          'surface s’affiche et passe au vert quand elle est juste.',
      restAt: 0.7,
      demo: (context, t) {
        final drag = demoPhase(t, 0.15, 0.6);
        final cols = 1 + (drag * 2).round();
        final rows = 1 + drag.round();
        final area = cols * rows;
        final c = DemoColors.of(context);
        final ok = area == 6;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
              decoration: BoxDecoration(
                color: ok ? ZenColors.jade : c.ink,
                borderRadius: BorderRadius.circular(20),
              ),
              child: DemoLabel(
                '$area',
                size: 15,
                color: ok ? ZenColors.ink : c.scheme.surface,
              ),
            ),
            const SizedBox(height: 8),
            _garden(
              context,
              rows: 2,
              cols: 4,
              width: 180,
              numbers: const {(1, 1): 6, (0, 3): 2},
              plots: [
                (
                  Parcel(0, 0, rows - 1, cols - 1),
                  ok ? _leaf : _plain(c),
                  t < 0.08 ? 0 : 1,
                ),
              ],
              press: demoPulse(t, 0.02, 0.15),
              finger: (cell, gap) => Offset.lerp(
                demoCellCenter(0, 0, cell, gap),
                demoCellCenter(1, 2, cell, gap),
                drag,
              )!,
            ),
          ],
        );
      },
    ),
    TutorialStep(
      title: 'Commence par l’évident',
      text:
          'Certains nombres n’ont qu’une place possible, souvent près d’un '
          'bord. Pose-les d’abord, le reste suit.',
      restAt: 0.9,
      demo: (context, t) => _garden(
        context,
        rows: 3,
        cols: 4,
        width: 170,
        // Le 4 du haut ne tient que couché : le 2 et le 6 suivent.
        numbers: const {(0, 2): 4, (1, 0): 2, (1, 2): 6},
        plots: [
          (const Parcel(0, 0, 0, 3), _sand, demoPhase(t, 0.15, 0.3)),
          (const Parcel(1, 0, 2, 0), _rose, demoPhase(t, 0.45, 0.58)),
          (const Parcel(1, 1, 2, 3), _leaf, demoPhase(t, 0.65, 0.78)),
        ],
      ),
    ),
    TutorialStep(
      title: 'Changer d’avis',
      text:
          'Touche une parcelle pour l’enlever, ou trace par-dessus pour la '
          'remplacer. Aucune pénalité, prends ton temps.',
      restAt: 0.3,
      demo: (context, t) {
        final gone = demoPhase(t, 0.42, 0.55);
        final back = demoPhase(t, 0.7, 0.85);
        return _garden(
          context,
          rows: 2,
          cols: 3,
          numbers: const {(0, 0): 2, (1, 1): 4},
          plots: [
            (const Parcel(0, 0, 0, 1), _sand, 1 - gone),
            (const Parcel(0, 0, 1, 0), _rose, back),
          ],
          press: demoPulse(t, 0.3, 0.5),
          finger: (cell, gap) => demoCellCenter(0, 1, cell, gap),
        );
      },
    ),
  ],
);
