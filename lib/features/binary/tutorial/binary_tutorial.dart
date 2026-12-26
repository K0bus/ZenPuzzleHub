import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/tutorial/demo_kit.dart';
import '../../../core/tutorial/game_tutorial.dart';

const _sunColor = Color(0xFFF2B84B);
const _moonColor = Color(0xFF8FA3E8);

const _e = 0; // vide
const _s = 1; // soleil
const _m = 2; // lune

/// Soleil (1) ou lune (2), dessiné à l'échelle [scale] (0..1) de la case.
class _Symbol extends StatelessWidget {
  const _Symbol(this.value, {this.scale = 1});

  final int value;
  final double scale;

  @override
  Widget build(BuildContext context) => value == _e || scale <= 0
      ? const SizedBox.expand()
      : SizedBox.expand(
          child: CustomPaint(painter: _SymbolPainter(value, scale)),
        );
}

class _SymbolPainter extends CustomPainter {
  _SymbolPainter(this.value, this.scale);

  final int value;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide * scale;
    final o = size.center(Offset.zero);
    if (value == _s) {
      final paint = Paint()..color = _sunColor;
      canvas.drawCircle(o, s * 0.2, paint);
      final ray = Paint()
        ..color = _sunColor
        ..strokeWidth = s * 0.06
        ..strokeCap = StrokeCap.round;
      for (var k = 0; k < 8; k++) {
        final a = k * math.pi / 4;
        final d = Offset(math.cos(a), math.sin(a));
        canvas.drawLine(o + d * (s * 0.3), o + d * (s * 0.38), ray);
      }
    } else {
      final disc = Path()..addOval(Rect.fromCircle(center: o, radius: s * 0.3));
      final bite = Path()
        ..addOval(
          Rect.fromCircle(
            center: o + Offset(s * 0.13, -s * 0.08),
            radius: s * 0.26,
          ),
        );
      canvas.drawPath(
        Path.combine(PathOperation.difference, disc, bite),
        Paint()..color = _moonColor,
      );
    }
  }

  @override
  bool shouldRepaint(_SymbolPainter old) =>
      old.value != value || old.scale != scale;
}

/// Petite pastille « = » ou « × » posée entre deux cases.
class _Sign extends StatelessWidget {
  const _Sign(this.text, {required this.size, this.opacity = 1});

  final String text;
  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Opacity(
      opacity: opacity.clamp(0.0, 1.0),
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: scheme.surface,
          shape: BoxShape.circle,
          border: Border.all(color: scheme.outlineVariant, width: 1.5),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: size * 0.78,
            height: 1,
            fontWeight: FontWeight.w700,
            color: scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

/// Grille de démo : [values] ligne par ligne, avec options de mise en valeur.
Widget _board(
  BuildContext context, {
  required int rows,
  required int cols,
  required int Function(int r, int c) value,
  double width = 160,
  double Function(int r, int c)? scale,
  Color? Function(int r, int c)? tint,
  Widget Function(double cell, double gap)? overlay,
}) {
  final c = DemoColors.of(context);
  return SizedBox(
    width: width,
    child: DemoGrid(
      rows: rows,
      cols: cols,
      cellColor: (r, col) => tint?.call(r, col) ?? c.cell,
      cellChild: (r, col) =>
          _Symbol(value(r, col), scale: scale?.call(r, col) ?? 1),
      overlay: overlay,
    ),
  );
}

/// Grille équilibrée de l'étape 4 : valide, lignes et colonnes toutes
/// différentes, jamais trois symboles identiques à la suite.
const _solved = [
  [_s, _m, _s, _m],
  [_m, _s, _m, _s],
  [_s, _s, _m, _m],
  [_m, _m, _s, _s],
];

GameTutorial binaryTutorial() => GameTutorial(
  loop: const Duration(milliseconds: 4000),
  steps: [
    TutorialStep(
      title: 'Soleils et lunes',
      text:
          'Remplis la grille avec des soleils et des lunes en respectant '
          'trois règles. Certaines cases sont déjà données.',
      restAt: 0.9,
      demo: (context, t) {
        // Les cases se remplissent une à une (ordre de lecture).
        final cells = [
          for (var r = 0; r < 3; r++)
            for (var c = 0; c < 3; c++) _solved3[r][c],
        ];
        return _board(
          context,
          rows: 3,
          cols: 3,
          width: 150,
          value: (r, c) => cells[r * 3 + c],
          scale: (r, c) {
            final i = r * 3 + c;
            if (_given3.contains(i)) return 1;
            final from = 0.1 + i * 0.08;
            return demoPhase(t, from, from + 0.12);
          },
        );
      },
    ),
    TutorialStep(
      title: 'Touche pour alterner',
      text:
          'Chaque appui change la case : vide, soleil, lune, puis vide à '
          'nouveau. Les cases données ne bougent pas.',
      restAt: 0.55,
      demo: (context, t) {
        // Trois appuis : vide → soleil → lune → vide.
        final v = t < 0.2
            ? _e
            : t < 0.45
            ? _s
            : t < 0.7
            ? _m
            : _e;
        final press = [
          0.18,
          0.43,
          0.68,
        ].map((p) => demoPulse(t, p - 0.06, p + 0.08)).reduce(math.max);
        return _board(
          context,
          rows: 3,
          cols: 3,
          width: 150,
          value: (r, c) => (r, c) == (1, 1)
              ? v
              : (r, c) == (0, 0)
              ? _s
              : _e,
          tint: (r, c) => (r, c) == (0, 0)
              ? DemoColors.of(context).cell.withValues(alpha: 0.6)
              : null,
          overlay: (cell, gap) => Stack(
            children: [
              DemoFingerAt(
                at: demoCellCenter(1, 1, cell, gap) + const Offset(8, 10),
                press: press,
                size: 34,
              ),
            ],
          ),
        );
      },
    ),
    TutorialStep(
      title: 'Pas trois à la suite',
      text:
          'Jamais plus de deux soleils ou de deux lunes côte à côte, en '
          'ligne comme en colonne. Le troisième doit être différent.',
      restAt: 0.85,
      demo: (context, t) {
        // Soleil, soleil, puis un troisième soleil refusé → lune.
        final bad = demoPulse(t, 0.2, 0.55);
        final fixed = t >= 0.6;
        return _board(
          context,
          rows: 1,
          cols: 4,
          width: 200,
          value: (r, c) => switch (c) {
            0 || 1 => _s,
            2 => t < 0.2 ? _e : (fixed ? _m : _s),
            _ => _e,
          },
          scale: (r, c) => c == 2 ? (fixed ? demoPhase(t, 0.6, 0.72) : 1) : 1,
          tint: (r, c) {
            if (c == 2 && !fixed && t >= 0.2) {
              return Color.lerp(
                DemoColors.of(context).cell,
                ZenColors.error.withValues(alpha: 0.35),
                bad.clamp(0.4, 1.0),
              );
            }
            return null;
          },
        );
      },
    ),
    TutorialStep(
      title: 'Équilibre et unicité',
      text:
          'Chaque ligne et chaque colonne contient autant de soleils que '
          'de lunes. Deux lignes, ou deux colonnes, ne sont jamais '
          'identiques.',
      restAt: 0.9,
      demo: (context, t) {
        final c = DemoColors.of(context);
        // Une ligne puis une colonne s'illuminent tour à tour.
        final row = demoPulse(t, 0.1, 0.45);
        final col = demoPulse(t, 0.5, 0.85);
        return _board(
          context,
          rows: 4,
          cols: 4,
          width: 170,
          value: (r, col) => _solved[r][col],
          tint: (r, cc) {
            final k = math.max(r == 2 ? row : 0.0, cc == 1 ? col : 0.0);
            return k <= 0
                ? null
                : Color.lerp(c.cell, c.accentSoft, k.clamp(0.0, 1.0));
          },
        );
      },
    ),
    TutorialStep(
      title: 'Les signes = et ×',
      text:
          'Entre deux cases, « = » veut dire même symbole et « × » '
          'symboles différents. Ils apparaissent dans la variante Signes.',
      restAt: 0.9,
      demo: (context, t) {
        final a = demoPhase(t, 0.15, 0.3);
        final b = demoPhase(t, 0.5, 0.65);
        return _board(
          context,
          rows: 1,
          cols: 3,
          width: 190,
          value: (r, c) => switch (c) {
            0 => _s,
            1 => _s,
            _ => _m,
          },
          scale: (r, c) => switch (c) {
            0 => 1,
            1 => demoPhase(t, 0.3, 0.42),
            _ => demoPhase(t, 0.65, 0.77),
          },
          overlay: (cell, gap) => Stack(
            children: [
              Positioned(
                left: cell + gap / 2 - 11,
                top: cell / 2 - 11,
                child: _Sign('=', size: 22, opacity: a),
              ),
              Positioned(
                left: 2 * cell + gap * 1.5 - 11,
                top: cell / 2 - 11,
                child: _Sign('×', size: 22, opacity: b),
              ),
            ],
          ),
        );
      },
    ),
    TutorialStep(
      title: 'Erreur et indice',
      text:
          'Une case qui enfreint une règle devient rouge et coûte une '
          'vie. Bloqué ? L’indice te montre quelle case remplir.',
      restAt: 0.85,
      demo: (context, t) {
        final c = DemoColors.of(context);
        final err = demoPulse(t, 0.1, 0.4);
        final hint = demoPulse(t, 0.55, 0.9);
        // Un 3e « lune » est refusé (rouge), puis l'indice désigne la 4e case.
        return _board(
          context,
          rows: 1,
          cols: 4,
          width: 200,
          value: (r, col) => switch (col) {
            0 || 1 => _m,
            2 => t < 0.1 ? _e : (t < 0.45 ? _m : _s),
            _ => _e,
          },
          tint: (r, col) {
            if (col == 2 && t >= 0.1 && t < 0.45) {
              return Color.lerp(
                c.cell,
                ZenColors.error.withValues(alpha: 0.35),
                err.clamp(0.4, 1.0),
              );
            }
            if (col == 3) {
              return Color.lerp(
                c.cell,
                ZenColors.amber.withValues(alpha: 0.4),
                hint,
              );
            }
            return null;
          },
        );
      },
    ),
  ],
);

/// Mini-grille 3×3 de l'étape 1 (solution) et cases données.
const _solved3 = [
  [_s, _m, _s],
  [_m, _s, _m],
  [_m, _s, _s],
];
const _given3 = {0, 4, 7};
