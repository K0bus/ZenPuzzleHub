import 'package:material_ui/material_ui.dart';

import '../../../core/progress/game_kind.dart';
import '../../../core/tutorial/demo_kit.dart';
import '../../../core/tutorial/game_tutorial.dart';
import '../ui/tents_glyphs.dart';

/// Un symbole posé sur une case, avec son échelle (0 = invisible, 1 = plein).
typedef _Mark = (Glyph, double);

Widget _glyph(Glyph g, double scale, double pad) => scale <= 0
    ? const SizedBox.shrink()
    : Transform.scale(
        scale: scale,
        child: Padding(
          padding: EdgeInsets.all(pad),
          child: CustomPaint(painter: GlyphPainter(g)),
        ),
      );

/// Petit terrain [rows]×[cols] : [marks] (case → symbole), [red] (cases en
/// conflit, 0..1), [hint] (case signalée par l'indice, 0..1), doigt facultatif.
Widget _field(
  BuildContext context, {
  required int rows,
  required int cols,
  Map<(int, int), _Mark> marks = const {},
  Map<(int, int), double> red = const {},
  Map<(int, int), double> hint = const {},
  Map<(int, int), double> grassBg = const {},
  Offset Function(double cell, double gap)? finger,
  double press = 0,
  double width = 150,
}) {
  final c = DemoColors.of(context);
  final scheme = Theme.of(context).colorScheme;
  return SizedBox(
    width: width,
    child: DemoGrid(
      rows: rows,
      cols: cols,
      cellColor: (r, col) {
        var bg = c.cell;
        final g = grassBg[(r, col)] ?? 0;
        if (g > 0) {
          bg = Color.lerp(bg, GameKind.tents.color.withValues(alpha: 0.2), g)!;
        }
        final h = hint[(r, col)] ?? 0;
        if (h > 0) bg = Color.lerp(bg, scheme.primary.withAlpha(110), h)!;
        final e = red[(r, col)] ?? 0;
        if (e > 0) bg = Color.lerp(bg, scheme.error.withAlpha(90), e)!;
        return bg;
      },
      cellChild: (r, col) {
        final m = marks[(r, col)];
        return m == null
            ? null
            : _glyph(m.$1, m.$2, m.$1 == Glyph.tree ? 2 : 4);
      },
      overlay: finger == null
          ? null
          : (cell, gap) => Stack(
              children: [
                DemoFingerAt(at: finger(cell, gap), press: press, size: 30),
              ],
            ),
    ),
  );
}

GameTutorial tentsTutorial() => GameTutorial(
  loop: const Duration(milliseconds: 4000),
  steps: [
    TutorialStep(
      title: 'Une tente par arbre',
      text:
          'Place une tente juste à côté de chaque arbre, au-dessus, '
          'en dessous ou sur le côté, mais pas en diagonale.',
      restAt: 0.85,
      demo: (context, t) => _field(
        context,
        rows: 3,
        cols: 3,
        marks: {
          (0, 0): (Glyph.tree, 1),
          (2, 2): (Glyph.tree, 1),
          (0, 1): (Glyph.tent, demoPhase(t, 0.2, 0.4)),
          (2, 1): (Glyph.tent, demoPhase(t, 0.5, 0.7)),
        },
      ),
    ),
    TutorialStep(
      title: 'Touche, touche, glisse',
      text:
          'Une touche pose une tente, la suivante de l’herbe, la dernière '
          'efface. Glisse sur plusieurs cases pour semer de l’herbe.',
      restAt: 0.9,
      demo: (context, t) {
        // Case (0,0) : tente → herbe → vide ; ligne du bas : glissé d’herbe.
        final tent = demoPhase(t, 0.08, 0.16) - demoPhase(t, 0.3, 0.38);
        final grass = demoPhase(t, 0.3, 0.38) - demoPhase(t, 0.5, 0.58);
        final drag = demoPhase(t, 0.65, 0.92) * 3;
        double sow(int col) => (drag - col).clamp(0.0, 1.0);
        final onTop = t < 0.62;
        return _field(
          context,
          rows: 2,
          cols: 3,
          marks: {
            (0, 0): grass > 0.01
                ? (Glyph.grass, grass)
                : (Glyph.tent, tent.clamp(0.0, 1.0)),
            (1, 0): (Glyph.grass, sow(0)),
            (1, 1): (Glyph.grass, sow(1)),
            (1, 2): (Glyph.grass, sow(2)),
          },
          press: onTop
              ? [
                  demoPulse(t, 0.04, 0.16),
                  demoPulse(t, 0.26, 0.38),
                  demoPulse(t, 0.46, 0.58),
                ].reduce((a, b) => a > b ? a : b)
              : 0.5,
          finger: (cell, gap) => onTop
              ? demoCellCenter(0, 0, cell, gap)
              : Offset.lerp(
                  demoCellCenter(1, 0, cell, gap),
                  demoCellCenter(1, 2, cell, gap),
                  drag / 3,
                )!,
        );
      },
    ),
    TutorialStep(
      title: 'Jamais en contact',
      text:
          'Deux tentes ne se touchent jamais, même par un coin. '
          'Une tente de trop se met en rouge pour te prévenir.',
      restAt: 0.8,
      demo: (context, t) {
        final second = demoPhase(t, 0.2, 0.35);
        final red = demoPhase(t, 0.4, 0.5);
        return _field(
          context,
          rows: 3,
          cols: 3,
          marks: {
            (0, 0): (Glyph.tree, 1),
            (1, 1): (Glyph.tent, 1),
            (0, 1): (Glyph.tent, second),
            (2, 2): (Glyph.tree, 1),
          },
          red: {(0, 1): red, (1, 1): red},
        );
      },
    ),
    TutorialStep(
      title: 'Les nombres du bord',
      text:
          'Chaque nombre dit combien de tentes la ligne ou la colonne '
          'contient. Quand le compte est bon, passe à la suite.',
      restAt: 0.85,
      demo: (context, t) {
        final c = DemoColors.of(context);
        final a = demoPhase(t, 0.25, 0.4);
        final b = demoPhase(t, 0.5, 0.65);
        // Grille 4×4 : ligne et colonne 0 portent les nombres, le terrain
        // est en (1..3, 1..3).
        const counts = [1, 0, 1];
        Color? tint(double v) =>
            Color.lerp(null, GameKind.tents.color.withValues(alpha: 0.35), v);
        return SizedBox(
          width: 170,
          child: DemoGrid(
            rows: 4,
            cols: 4,
            cellColor: (r, col) {
              if (r == 0 || col == 0) {
                final k = r == 0 ? col - 1 : r - 1;
                if (r == 0 && col == 0) return Colors.transparent;
                final v = (k == 0) ? a : (k == 2 ? b : 0.0);
                return tint(v) ?? Colors.transparent;
              }
              return c.cell;
            },
            cellChild: (r, col) {
              if (r == 0 && col == 0) return null;
              if (r == 0) return DemoLabel('${counts[col - 1]}', size: 16);
              if (col == 0) return DemoLabel('${counts[r - 1]}', size: 16);
              final rr = r - 1, cc = col - 1;
              if ((rr, cc) == (0, 1) || (rr, cc) == (2, 1)) {
                return _glyph(Glyph.tree, 1, 2);
              }
              if ((rr, cc) == (0, 0)) return _glyph(Glyph.tent, a, 4);
              if ((rr, cc) == (2, 2)) return _glyph(Glyph.tent, b, 4);
              return null;
            },
          ),
        );
      },
    ),
    TutorialStep(
      title: 'Rouge, indice, annuler',
      text:
          'Une case rouge est mal placée : aucune pénalité. L’indice '
          'te la montre, et Annuler revient en arrière.',
      restAt: 0.4,
      demo: (context, t) {
        final c = DemoColors.of(context);
        final fix = demoPhase(t, 0.7, 0.85);
        final hint = demoPhase(t, 0.3, 0.4);
        final red = demoPhase(t, 0.1, 0.2) * (1 - fix);
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _field(
              context,
              rows: 2,
              cols: 3,
              width: 130,
              marks: {
                (0, 0): (Glyph.tree, 1),
                (0, 1): (Glyph.tent, 1),
                (1, 2): (Glyph.tent, 1 - fix),
              },
              red: {(1, 2): red},
              hint: {(1, 2): hint * (1 - fix)},
            ),
            const SizedBox(height: 10),
            Icon(
              Icons.undo_rounded,
              size: 28,
              color: Color.lerp(c.muted, c.accent, demoPulse(t, 0.6, 0.85)),
            ),
          ],
        );
      },
    ),
  ],
);
