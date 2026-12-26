import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:material_ui/material_ui.dart';

import '../../../core/progress/game_kind.dart';
import '../../../core/tutorial/demo_kit.dart';
import '../../../core/tutorial/game_tutorial.dart';

/// Tutoriel de Tuyaux : relier la source à l'arrivée en tournant les tuiles.
GameTutorial pipesTutorial() => GameTutorial(
  steps: [
    TutorialStep(
      title: 'Relier source et arrivée',
      text:
          "Le liquide entre par la gauche et doit atteindre l'arrivée, "
          'à droite. À toi de poser le chemin.',
      restAt: 0.95,
      demo: (context, t) => _demo(context, [
        _tile(_h, fill: demoPhase(t, 0.2, 0.4), source: true),
        _tile(_h, fill: demoPhase(t, 0.4, 0.6)),
        _tile(_h, fill: demoPhase(t, 0.6, 0.8), sink: true),
      ]),
    ),
    TutorialStep(
      title: 'Un appui, un quart',
      text:
          'Touche une tuile pour la tourner d’un quart de tour. '
          'Appuie encore si besoin, jusqu’à la bonne position.',
      restAt: 0.9,
      demo: (context, t) {
        // Coin : deux appuis, deux quarts de tour (aucun liquide ici).
        final turns = demoPhase(t, 0.2, 0.4) + demoPhase(t, 0.55, 0.75);
        return _demo(
          context,
          [
            _tile(_h),
            _tile(_corner, angle: (turns - 2) * math.pi / 2, selected: true),
            _tile(_h),
          ],
          fingers: [(1, demoPhase(t, 0.15, 0.35)), (1, demoPhase(t, 0.5, 0.7))],
          t: t,
          fingerWindows: const [(0.15, 0.4), (0.5, 0.75)],
        );
      },
    ),
    TutorialStep(
      title: 'Le liquide suit le chemin',
      text:
          'Dès que les tuyaux sont reliés depuis la source, le liquide '
          'coule et les remplit un à un.',
      restAt: 0.95,
      demo: (context, t) {
        final turn = demoPhase(t, 0.2, 0.38);
        return _demo(
          context,
          [
            _tile(_h, fill: demoPhase(t, 0.42, 0.55), source: true),
            _tile(
              _h,
              angle: -(1 - turn) * math.pi / 2,
              fill: demoPhase(t, 0.55, 0.7),
            ),
            _tile(_h, fill: demoPhase(t, 0.7, 0.85), sink: true),
          ],
          fingers: [(1, demoPhase(t, 0.12, 0.3))],
          t: t,
          fingerWindows: const [(0.12, 0.4)],
        );
      },
    ),
    TutorialStep(
      title: 'Un tuyau coupé, du vide',
      text:
          'Un tuyau coupé arrête le liquide : tout ce qui est au-delà '
          'reste vide. Cherche la tuile qui casse le chemin.',
      restAt: 0.9,
      demo: (context, t) => _demo(context, [
        _tile(_h, fill: demoPhase(t, 0.2, 0.45), source: true),
        _tile(_v, fill: 0, broken: demoPulse(t, 0.5, 0.8)),
        _tile(_h, fill: 0, sink: true),
      ]),
    ),
    TutorialStep(
      title: 'Les étapes marquées',
      text:
          'Un rond indique une étape à traverser. Il se remplit quand le '
          'liquide y passe : le chemin doit toutes les visiter.',
      restAt: 0.95,
      demo: (context, t) => _demo(context, [
        _tile(_h, fill: demoPhase(t, 0.2, 0.4), source: true),
        _tile(
          _h,
          fill: demoPhase(t, 0.4, 0.6),
          check: demoPhase(t, 0.5, 0.6),
          hasCheck: true,
        ),
        _tile(_h, fill: demoPhase(t, 0.6, 0.8), sink: true),
      ]),
    ),
    TutorialStep(
      title: 'Respire, tu y es',
      text:
          "Quand le liquide atteint l'arrivée en passant par chaque étape, "
          "c'est gagné. Selon la grille, les coups peuvent être comptés.",
      restAt: 0.95,
      demo: (context, t) {
        final done = demoPhase(t, 0.8, 0.95);
        return _demo(context, [
          _tile(_h, fill: demoPhase(t, 0.15, 0.35), source: true),
          _tile(
            _h,
            fill: demoPhase(t, 0.35, 0.55),
            check: demoPhase(t, 0.45, 0.55),
            hasCheck: true,
          ),
          _tile(_h, fill: demoPhase(t, 0.55, 0.75), sink: true),
        ], glow: done);
      },
    ),
  ],
);

// --- Mini-moteur de démo ---------------------------------------------------

/// Forme d'un tuyau, en coordonnées unitaires (0–1), du bord d'entrée vers le
/// bord de sortie.
const _h = <Offset>[Offset(0, 0.5), Offset(1, 0.5)];
const _v = <Offset>[Offset(0.5, 0), Offset(0.5, 1)];
const _corner = <Offset>[Offset(0, 0.5), Offset(0.5, 0.5), Offset(0.5, 1)];

class _Tile {
  const _Tile(
    this.pts, {
    this.fill = 0,
    this.angle = 0,
    this.source = false,
    this.sink = false,
    this.hasCheck = false,
    this.check = 0,
    this.broken = 0,
    this.selected = false,
  });

  final List<Offset> pts;
  final double fill;
  final double angle;
  final bool source;
  final bool sink;
  final bool hasCheck;
  final double check;
  final double broken;
  final bool selected;
}

_Tile _tile(
  List<Offset> pts, {
  double fill = 0,
  double angle = 0,
  bool source = false,
  bool sink = false,
  bool hasCheck = false,
  double check = 0,
  double broken = 0,
  bool selected = false,
}) => _Tile(
  pts,
  fill: fill,
  angle: angle,
  source: source,
  sink: sink,
  hasCheck: hasCheck,
  check: check,
  broken: broken,
  selected: selected,
);

/// Démo : bande de 3 tuiles sur la ligne centrale d'une grille 3×3.
/// [fingers] : (colonne, appui) ; [fingerWindows] : fenêtres où le doigt est
/// visible, selon [t].
Widget _demo(
  BuildContext context,
  List<_Tile> row, {
  List<(int, double)> fingers = const [],
  List<(double, double)> fingerWindows = const [],
  double t = 0,
  double glow = 0,
}) {
  final c = DemoColors.of(context);
  final liquid = GameKind.pipes.color;
  return SizedBox(
    width: 168,
    child: DemoGrid(
      rows: 3,
      cols: 3,
      cellColor: (r, col) => r == 1 && glow > 0
          ? Color.lerp(c.cell, liquid.withValues(alpha: 0.25), glow)
          : c.cell,
      cellChild: (r, col) {
        if (r != 1) return null;
        return _PipeCell(row[col], liquid: liquid, dry: c.line, ink: c.muted);
      },
      overlay: (cell, gap) {
        var visible = false;
        var press = 0.0;
        var col = 1;
        for (var i = 0; i < fingers.length; i++) {
          final w = i < fingerWindows.length ? fingerWindows[i] : (0.0, 1.0);
          if (t >= w.$1 && t <= w.$2) {
            visible = true;
            press = fingers[i].$2;
            col = fingers[i].$1;
          }
        }
        return Stack(
          children: [
            DemoFingerAt(
              at: demoCellCenter(1, col, cell, gap) + Offset(0, cell * 0.1),
              press: press,
              visible: visible,
              size: 30,
            ),
          ],
        );
      },
    ),
  );
}

class _PipeCell extends StatelessWidget {
  const _PipeCell(
    this.tile, {
    required this.liquid,
    required this.dry,
    required this.ink,
  });

  final _Tile tile;
  final Color liquid;
  final Color dry;
  final Color ink;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.infinite,
    painter: _PipePainter(
      tile,
      liquid,
      dry,
      ink,
      Theme.of(context).colorScheme.surface,
    ),
  );
}

class _PipePainter extends CustomPainter {
  _PipePainter(this.tile, this.liquid, this.dry, this.ink, this.surface);

  final _Tile tile;
  final Color liquid;
  final Color dry;
  final Color ink;
  final Color surface;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width * 0.3;
    Path path() {
      final p = Path();
      for (var i = 0; i < tile.pts.length; i++) {
        final o = Offset(tile.pts[i].dx * s.width, tile.pts[i].dy * s.height);
        i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
      }
      return p;
    }

    Paint stroke(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.butt
      ..strokeJoin = StrokeJoin.round;

    canvas.save();
    canvas.translate(s.width / 2, s.height / 2);
    canvas.rotate(tile.angle);
    canvas.translate(-s.width / 2, -s.height / 2);
    canvas.drawPath(path(), stroke(dry));
    if (tile.fill > 0) {
      final wet = Path();
      for (final PathMetric m in path().computeMetrics()) {
        wet.addPath(m.extractPath(0, m.length * tile.fill), Offset.zero);
      }
      canvas.drawPath(wet, stroke(liquid));
    }
    if (tile.broken > 0) {
      // Petit marqueur : le liquide s'arrête ici.
      canvas.drawCircle(
        Offset(0, s.height / 2),
        w * 0.55 * tile.broken,
        Paint()..color = ink.withValues(alpha: 0.5 * tile.broken),
      );
    }
    canvas.restore();

    if (tile.hasCheck) {
      final c = s.center(Offset.zero);
      canvas.drawCircle(
        c,
        w * 0.78,
        Paint()..color = Color.lerp(dry, liquid, tile.check)!,
      );
      canvas.drawCircle(c, w * 0.3, Paint()..color = surface);
    }
    if (tile.source) {
      canvas.drawCircle(
        Offset(w * 0.2, s.height / 2),
        w * 0.45,
        Paint()..color = liquid,
      );
    }
    if (tile.sink) {
      canvas.drawCircle(
        Offset(s.width - w * 0.2, s.height / 2),
        w * 0.45,
        Paint()..color = Color.lerp(dry, liquid, tile.fill >= 1 ? 1 : 0)!,
      );
    }
    if (tile.selected) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(8)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = liquid.withValues(alpha: 0.6),
      );
    }
  }

  @override
  bool shouldRepaint(_PipePainter old) =>
      old.tile != tile || old.liquid != liquid || old.dry != dry;
}
