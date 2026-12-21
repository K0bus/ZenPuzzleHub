import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/engine/game_session.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/game_scaffold.dart';
import '../../../core/widgets/puzzle_loader.dart';
import '../engine/numbersum_engine.dart';
import '../state/numbersum_controller.dart';

class NumberSumScreen extends StatelessWidget {
  const NumberSumScreen({super.key, required this.session});

  final GameSession session;

  @override
  Widget build(BuildContext context) => PuzzleLoader<NumberSumPuzzle>(
    session: session,
    generate: NumberSumEngine.generate,
    builder: (context, p) => _NumberSumGame(session: session, puzzle: p),
  );
}

class _NumberSumGame extends StatefulWidget {
  const _NumberSumGame({required this.session, required this.puzzle});

  final GameSession session;
  final NumberSumPuzzle puzzle;

  @override
  State<_NumberSumGame> createState() => _NumberSumGameState();
}

class _NumberSumGameState extends State<_NumberSumGame> {
  late final NumberSumController _c = NumberSumController(widget.puzzle);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GameScaffold(
    session: widget.session,
    controller: _c,
    help: 'Touche pour retirer · appui long pour garder',
    board: ListenableBuilder(
      listenable: _c,
      builder: (context, _) => _Board(c: _c),
    ),
  );
}

class _Board extends StatelessWidget {
  const _Board({required this.c});

  final NumberSumController c;

  @override
  Widget build(BuildContext context) {
    final n = c.size;
    final scheme = Theme.of(context).colorScheme;
    final hinted = c.hint?.cells.toSet() ?? const <int>{};
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, box) {
          final cs = box.maxWidth / (n + 1);
          return Column(
            children: [
              for (var r = 0; r < n; r++)
                SizedBox(
                  height: cs,
                  child: Row(
                    children: [
                      for (var col = 0; col < n; col++)
                        _cell(r * n + col, cs, hinted, scheme),
                      _Target(
                        size: cs,
                        target: c.puzzle.rowTargets[r],
                        current: c.lineSum(c.rowCells(r)),
                      ),
                    ],
                  ),
                ),
              SizedBox(
                height: cs,
                child: Row(
                  children: [
                    for (var col = 0; col < n; col++)
                      _Target(
                        size: cs,
                        target: c.puzzle.colTargets[col],
                        current: c.lineSum(c.colCells(col)),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _cell(int i, double cs, Set<int> hinted, ColorScheme scheme) {
    final mark = c.marks[i];
    final removed = mark == CellMark.removed;
    var bg = scheme.surfaceContainerHigh;
    if (hinted.contains(i)) bg = ZenColors.amber.withValues(alpha: 0.35);
    if (c.errorCell == i) bg = ZenColors.error.withValues(alpha: 0.35);
    return GestureDetector(
      onTap: () => c.tap(i),
      onLongPress: () => c.tap(i, longPress: true),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        width: cs - cs * 0.12,
        height: cs - cs * 0.12,
        margin: EdgeInsets.all(cs * 0.06),
        decoration: BoxDecoration(
          color: removed ? Colors.transparent : bg,
          borderRadius: BorderRadius.circular(cs * 0.28),
          border: Border.all(
            color: mark == CellMark.kept
                ? ZenColors.jade
                : removed
                ? scheme.outlineVariant
                : Colors.transparent,
            width: 2,
          ),
        ),
        child: Center(
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 220),
            opacity: removed ? 0.2 : 1,
            child: Text(
              '${c.puzzle.values[i]}',
              style: TextStyle(
                fontSize: cs * 0.4,
                fontWeight: FontWeight.w500,
                color: scheme.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Somme visée : l'anneau se referme à mesure qu'on retire le superflu.
class _Target extends StatelessWidget {
  const _Target({
    required this.size,
    required this.target,
    required this.current,
  });

  final double size;
  final int target;
  final int current;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final done = current == target;
    final ratio = current == 0 ? 1.0 : (target / current).clamp(0.0, 1.0);
    return SizedBox(
      width: size,
      height: size,
      child: Padding(
        padding: EdgeInsets.all(size * 0.1),
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: ratio),
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
          builder: (context, v, _) => CustomPaint(
            painter: _RingPainter(
              ratio: v,
              done: done,
              track: scheme.surfaceContainerHighest,
            ),
            child: Center(
              child: Text(
                '$target',
                style: TextStyle(
                  fontSize: size * 0.32,
                  fontWeight: FontWeight.w600,
                  color: done ? const Color(0xFF04140F) : scheme.onSurface,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.ratio, required this.done, required this.track});

  final double ratio;
  final bool done;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final c = size.center(Offset.zero);
    final w = r * 0.14;
    if (done) {
      canvas.drawCircle(c, r, Paint()..color = ZenColors.jade);
      return;
    }
    canvas.drawCircle(
      c,
      r - w / 2,
      Paint()
        ..color = track
        ..style = PaintingStyle.stroke
        ..strokeWidth = w,
    );
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r - w / 2),
      -math.pi / 2,
      2 * math.pi * ratio,
      false,
      Paint()
        ..color = ZenColors.amber
        ..style = PaintingStyle.stroke
        ..strokeWidth = w
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.ratio != ratio || old.done != done || old.track != track;
}
