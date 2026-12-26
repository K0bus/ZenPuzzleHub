import 'package:material_ui/material_ui.dart';

import '../../../core/progress/game_kind.dart';
import '../../../core/tutorial/demo_kit.dart';
import '../../../core/tutorial/game_tutorial.dart';

/// Serpentin 3×3 : (ligne, colonne) dans l'ordre du trait.
const _snake = [
  (0, 0),
  (0, 1),
  (0, 2),
  (1, 2),
  (1, 1),
  (1, 0),
  (2, 0),
  (2, 1),
  (2, 2),
];

/// Numéros du serpentin : indice dans [_snake] → numéro affiché.
const _snakeNumbers = {0: 1, 4: 2, 8: 3};

/// Position (fractionnaire) le long de [path] pour un avancement [pos].
Offset _along(List<(int, int)> path, double pos, double cell, double gap) {
  final p = pos.clamp(0.0, path.length - 1.0);
  final i = p.floor().clamp(0, path.length - 2);
  final a = demoCellCenter(path[i].$1, path[i].$2, cell, gap);
  final b = demoCellCenter(path[i + 1].$1, path[i + 1].$2, cell, gap);
  return Offset.lerp(a, b, p - i)!;
}

class _TrailPainter extends CustomPainter {
  _TrailPainter(this.path, this.pos, this.cell, this.gap, this.color);

  final List<(int, int)> path;
  final double pos;
  final double cell;
  final double gap;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (pos <= 0) return;
    final p = Path()
      ..moveTo(
        demoCellCenter(path[0].$1, path[0].$2, cell, gap).dx,
        demoCellCenter(path[0].$1, path[0].$2, cell, gap).dy,
      );
    final whole = pos.floor().clamp(0, path.length - 1);
    for (var k = 1; k <= whole; k++) {
      final o = demoCellCenter(path[k].$1, path[k].$2, cell, gap);
      p.lineTo(o.dx, o.dy);
    }
    final end = _along(path, pos, cell, gap);
    p.lineTo(end.dx, end.dy);
    canvas.drawPath(
      p,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = cell * 0.3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_TrailPainter old) =>
      old.pos != pos || old.path != path || old.cell != cell;
}

/// Grille 3×3 avec numéros, trait jusqu'à [pos] (indice dans [path]), doigt
/// facultatif et cases mises en valeur ([flash] : case → 0..1).
Widget _board(
  BuildContext context, {
  required List<(int, int)> path,
  required Map<int, int> numbers,
  required double pos,
  bool finger = false,
  Offset Function(double cell, double gap)? fingerAt,
  Map<(int, int), double> flash = const {},
}) {
  final c = DemoColors.of(context);
  final color = GameKind.snap.color;
  final numAt = {for (final e in numbers.entries) path[e.key]: e.value};
  return SizedBox(
    width: 150,
    child: DemoGrid(
      rows: 3,
      cols: 3,
      cellColor: (r, col) {
        final k = path.indexWhere((e) => e == (r, col));
        final f = flash[(r, col)] ?? 0;
        if (f > 0) return Color.lerp(c.cell, c.muted.withAlpha(120), f);
        if (k >= 0 && k <= pos.floor()) return color.withValues(alpha: 0.4);
        return c.cell;
      },
      cellChild: (r, col) {
        final n = numAt[(r, col)];
        return n == null ? null : DemoLabel('$n', size: 20);
      },
      overlay: (cell, gap) => Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _TrailPainter(path, pos, cell, gap, color),
            ),
          ),
          if (finger)
            DemoFingerAt(
              at: fingerAt?.call(cell, gap) ?? _along(path, pos, cell, gap),
              press: 0.5,
              size: 30,
            ),
        ],
      ),
    ),
  );
}

GameTutorial snapTutorial() => GameTutorial(
  loop: const Duration(milliseconds: 4000),
  steps: [
    TutorialStep(
      title: 'Un seul trait',
      text:
          'Relie toutes les cases d’un seul trait, du 1 jusqu’au dernier '
          'numéro. Aucune case ne doit rester vide.',
      restAt: 0.9,
      demo: (context, t) => _board(
        context,
        path: _snake,
        numbers: _snakeNumbers,
        pos: demoPhase(t, 0.1, 0.85) * 8,
      ),
    ),
    TutorialStep(
      title: 'Glisse sans lever',
      text:
          'Pose le doigt sur le 1 puis glisse de case en case, sans '
          'diagonale. Le trait avance tant que tu restes appuyé.',
      restAt: 0.6,
      demo: (context, t) => _board(
        context,
        path: _snake,
        numbers: _snakeNumbers,
        pos: demoPhase(t, 0.15, 0.7) * 4,
        finger: true,
      ),
    ),
    TutorialStep(
      title: 'Numéros dans l’ordre',
      text:
          'Tu passes par les numéros dans l’ordre : le 3 reste fermé '
          'tant que tu n’as pas franchi le 2.',
      restAt: 0.5,
      demo: (context, t) {
        // 1 → tente le 3 (refusé) → revient → passe par le 2.
        const path = [(0, 0), (1, 0), (1, 1), (0, 1)];
        const numbers = {0: 1, 2: 2, 3: 3};
        final bump = demoPulse(t, 0.2, 0.5);
        final go = demoPhase(t, 0.55, 0.9) * 2;
        return _board(
          context,
          path: path,
          numbers: numbers,
          pos: go,
          finger: true,
          flash: {(0, 1): bump},
          fingerAt: (cell, gap) {
            if (t < 0.55) {
              final a = demoCellCenter(0, 0, cell, gap);
              final b = demoCellCenter(0, 1, cell, gap);
              return Offset.lerp(a, b, bump * 0.45)!;
            }
            return _along(path, go, cell, gap);
          },
        );
      },
    ),
    TutorialStep(
      title: 'Reculer pour corriger',
      text:
          'Glisse en arrière sur ton tracé pour l’effacer, ou touche '
          'Annuler. Un trait coincé coûte une vie sur cinq.',
      restAt: 0.45,
      demo: (context, t) {
        final out = demoPhase(t, 0.1, 0.45) * 3;
        final back = demoPhase(t, 0.55, 0.9) * 2;
        return _board(
          context,
          path: _snake,
          numbers: _snakeNumbers,
          pos: t < 0.5 ? out : 3 - back,
          finger: true,
        );
      },
    ),
    TutorialStep(
      title: 'Un coup de pouce',
      text:
          'Bloqué ? L’indice te montre la case par laquelle continuer. '
          'Il n’y a aucun chrono : prends ton temps.',
      restAt: 0.6,
      demo: (context, t) {
        final c = DemoColors.of(context);
        final pulse = demoPulse(t, 0.2, 0.8);
        return SizedBox(
          width: 150,
          child: DemoGrid(
            rows: 3,
            cols: 3,
            cellColor: (r, col) {
              if ((r, col) == (0, 2)) {
                return Color.lerp(
                  c.cell,
                  GameKind.snap.color.withValues(alpha: 0.8),
                  pulse,
                );
              }
              if (r == 0 && col < 2) {
                return GameKind.snap.color.withValues(alpha: 0.4);
              }
              return c.cell;
            },
            cellChild: (r, col) =>
                (r, col) == (0, 0) ? const DemoLabel('1', size: 20) : null,
          ),
        );
      },
    ),
  ],
);
