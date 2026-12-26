import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/tutorial/demo_kit.dart';
import '../../../core/tutorial/game_tutorial.dart';

const _palette = [
  Color(0xFFE5645F), // corail
  Color(0xFF5B8DEF), // bleu
  Color(0xFFF2D15C), // jaune
];
const _glyphs = ['●', '■', '▲'];

const double _tubeW = 36;
const double _gap = 14;
const double _layerH = 22;
const int _cap = 4;
const double _tubeH = _cap * _layerH + 10;
const double _lift = 14;

/// Une couche : indice de couleur et opacité.
typedef _Layer = (int color, double alpha);

/// Un tube de démo.
class _Tube {
  const _Tube(this.layers, {this.lift = 0, this.refuse = 0, this.alpha = 1});

  /// Du fond vers le sommet.
  final List<_Layer> layers;

  /// 0..1 : tube levé (sélectionné).
  final double lift;

  /// 0..1 : liseré d'erreur.
  final double refuse;

  /// Opacité du tube entier.
  final double alpha;
}

List<_Layer> _full(List<int> ids) => [for (final i in ids) (i, 1.0)];

double _tubeX(int i) => i * (_tubeW + _gap) + _tubeW / 2;

Widget _tubeWidget(BuildContext context, _Tube tube, bool shapes) {
  final c = DemoColors.of(context);
  return Opacity(
    opacity: tube.alpha,
    child: Transform.translate(
      offset: Offset(0, -_lift * tube.lift),
      child: Container(
        width: _tubeW,
        height: _tubeH,
        padding: const EdgeInsets.all(3),
        alignment: Alignment.bottomCenter,
        decoration: BoxDecoration(
          color: c.cell.withValues(alpha: 0.5),
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(6),
            bottom: Radius.circular(16),
          ),
          border: Border.all(
            color: Color.lerp(c.muted, ZenColors.error, tube.refuse)!,
            width: 2,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            for (final (id, a) in tube.layers.reversed)
              Container(
                height: _layerH - 3,
                margin: const EdgeInsets.only(top: 3),
                decoration: BoxDecoration(
                  color: _palette[id].withValues(alpha: a),
                  borderRadius: BorderRadius.circular(6),
                ),
                alignment: Alignment.center,
                child: shapes
                    ? Text(
                        _glyphs[id],
                        style: TextStyle(
                          fontSize: 13,
                          height: 1,
                          color: const Color(0xFF1B1B1B).withValues(alpha: a),
                        ),
                      )
                    : null,
              ),
          ],
        ),
      ),
    ),
  );
}

/// Rangée de tubes, doigt facultatif posé sur le tube [fingerTube].
Widget _row(
  BuildContext context,
  List<_Tube> tubes, {
  bool shapes = false,
  int? fingerTube,
  double press = 0,
  bool fingerVisible = true,
}) {
  final w = tubes.length * _tubeW + (tubes.length - 1) * _gap;
  return SizedBox(
    width: w,
    height: _tubeH + _lift,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        for (var i = 0; i < tubes.length; i++)
          Positioned(
            left: i * (_tubeW + _gap),
            bottom: 0,
            child: _tubeWidget(context, tubes[i], shapes),
          ),
        if (fingerTube != null)
          DemoFingerAt(
            at: Offset(_tubeX(fingerTube), _tubeH * 0.5 + _lift),
            press: press,
            size: 28,
            visible: fingerVisible,
          ),
      ],
    ),
  );
}

double _tapPress(double t, List<double> times, [double len = 0.12]) {
  for (final s in times) {
    if (t >= s && t < s + len) return (t - s) / len;
  }
  return 0;
}

/// Démo de versement : [src] et [dst] (du fond au sommet), [n] couches
/// versées de [src] vers [dst].
Widget _pour(
  BuildContext context,
  double t,
  List<int> src,
  List<int> dst,
  int n,
) {
  final p = demoPhase(t, 0.5, 0.78);
  final sel = demoPhase(t, 0.15, 0.25) * (1 - demoPhase(t, 0.5, 0.6));
  final moved = src.sublist(src.length - n);
  final srcLayers = [
    for (var i = 0; i < src.length; i++)
      (src[i], i >= src.length - n ? 1 - p : 1.0),
  ];
  final dstLayers = [
    for (final id in dst) (id, 1.0),
    for (final id in moved) (id, p),
  ];
  final onSrc = t < 0.45;
  return _row(
    context,
    [_Tube(srcLayers, lift: sel), _Tube(dstLayers)],
    fingerTube: onSrc ? 0 : 1,
    press: _tapPress(t, [0.15, 0.4]),
    fingerVisible: t < 0.85,
  );
}

GameTutorial colorSortTutorial() => GameTutorial(
  loop: const Duration(milliseconds: 4000),
  steps: [
    TutorialStep(
      title: 'Une couleur par tube',
      text:
          'Le but : que chaque tube soit plein d’une seule couleur. Il y a '
          'toujours des tubes vides pour t’aider à manœuvrer.',
      restAt: 0.9,
      demo: (context, t) {
        final k = demoPhase(t, 0.35, 0.75);
        List<_Layer> mix(List<int> from, List<int> to) => [
          for (var i = 0; i < from.length; i++)
            (k < 0.5 ? from[i] : to[i], 0.55 + 0.45 * (2 * (k - 0.5)).abs()),
        ];
        return _row(context, [
          _Tube(mix([0, 1, 0, 1], [0, 0, 0, 0])),
          _Tube(mix([1, 0, 1, 0], [1, 1, 1, 1])),
          const _Tube([]),
        ]);
      },
    ),
    TutorialStep(
      title: 'Touche, puis verse',
      text:
          'Touche un tube : il se lève. Touche ensuite le tube où verser, '
          'la couche du dessus y passe.',
      restAt: 0.9,
      demo: (context, t) => _pour(context, t, [1, 0], [0, 0], 1),
    ),
    TutorialStep(
      title: 'Toute la couche part',
      text:
          'Les couches identiques qui se touchent au sommet sont versées '
          'ensemble, tant que la destination a assez de place.',
      restAt: 0.9,
      demo: (context, t) => _pour(context, t, [1, 0, 0], [0], 2),
    ),
    TutorialStep(
      title: 'Quand c’est refusé',
      text:
          'Tu verses sur un tube vide ou sur la même couleur au sommet, et '
          'seulement s’il reste de la place. Sinon le tube clignote.',
      restAt: 0.55,
      demo: (context, t) {
        final sel = demoPhase(t, 0.15, 0.25);
        final refuse = demoPulse(t, 0.45, 0.8);
        return _row(
          context,
          [
            _Tube(_full([1, 0]), lift: sel),
            _Tube(_full([0, 2]), refuse: refuse),
          ],
          fingerTube: t < 0.4 ? 0 : 1,
          press: _tapPress(t, [0.15, 0.4]),
          fingerVisible: t < 0.85,
        );
      },
    ),
    TutorialStep(
      title: 'Renfort, annuler, indice',
      text:
          'Bloqué ? Ajoute un tube vide (une fois par partie), annule un coup '
          'ou demande l’indice. Formes ajoute un symbole à chaque couleur.',
      restAt: 0.9,
      demo: (context, t) {
        final extra = demoPhase(t, 0.15, 0.4);
        final shapes = t > 0.6;
        return _row(context, [
          _Tube(_full([0, 1, 2])),
          _Tube(_full([2, 1])),
          _Tube(_full([0])),
          _Tube(const [], alpha: extra),
        ], shapes: shapes);
      },
    ),
  ],
);
