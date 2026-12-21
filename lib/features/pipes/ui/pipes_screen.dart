import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/engine/game_session.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/game_scaffold.dart';
import '../../../core/widgets/puzzle_loader.dart';
import '../../../core/widgets/zen_ui.dart';
import '../engine/pipes_engine.dart';
import '../state/pipes_controller.dart';

class PipesScreen extends StatelessWidget {
  const PipesScreen({super.key, required this.session});

  final GameSession session;

  @override
  Widget build(BuildContext context) => PuzzleLoader<PipesPuzzle>(
    session: session,
    generate: PipesEngine.generate,
    builder: (context, p) => _PipesGame(session: session, puzzle: p),
  );
}

class _PipesGame extends StatefulWidget {
  const _PipesGame({required this.session, required this.puzzle});

  final GameSession session;
  final PipesPuzzle puzzle;

  @override
  State<_PipesGame> createState() => _PipesGameState();
}

class _PipesGameState extends State<_PipesGame> {
  late final PipesController _c = PipesController(widget.puzzle);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GameScaffold(
    session: widget.session,
    controller: _c,
    progress: (context) {
      final muted = Theme.of(context).textTheme.bodyLarge
          ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);
      final steps = _c.puzzle.checkpoints;
      final reached =
          _c.wet.contains(_c.puzzle.sinkCell) &&
          _c.masks[_c.puzzle.sinkCell] & Dir.e != 0;
      return Column(
        children: [
          if (_c.puzzle.maxMoves != null)
            ProgressLine(
              label: 'Coups',
              value: _c.movesLeft! / _c.puzzle.maxMoves!,
              color: ZenColors.jade,
              trailing: '${_c.movesLeft}',
            ),
          const SizedBox(height: 14),
          Row(
            children: [
              Text(
                'Étapes ${steps.where(_c.wet.contains).length} / ${steps.length}',
                style: muted,
              ),
              const Spacer(),
              Text(
                reached ? 'Arrivée atteinte' : 'Arrivée à atteindre',
                style: muted,
              ),
            ],
          ),
        ],
      );
    },
    help: "Touche une tuile pour la tourner : relie la source à l'arrivée",
    board: ListenableBuilder(
      listenable: _c,
      builder: (context, _) => _Board(c: _c),
    ),
  );
}

class _Board extends StatelessWidget {
  const _Board({required this.c});

  final PipesController c;

  @override
  Widget build(BuildContext context) {
    final n = c.size;
    final scheme = Theme.of(context).colorScheme;
    final hinted = c.hint?.cells.toSet() ?? const <int>{};
    final start = c.puzzle.start;
    return AspectRatio(
      aspectRatio: (n + 1) / n,
      child: LayoutBuilder(
        builder: (context, box) {
          final cs = box.maxWidth / (n + 1);
          final half = cs / 2;
          Widget marker(int row, bool source) => Positioned(
            left: source ? 0 : half + n * cs,
            top: row * cs,
            width: half,
            height: cs,
            child: CustomPaint(
              painter: _EndPainter(
                source: source,
                wet:
                    source ||
                    c.wet.contains(c.puzzle.sinkCell) &&
                        c.masks[c.puzzle.sinkCell] & Dir.e != 0,
              ),
            ),
          );
          return Stack(
            children: [
              marker(c.puzzle.sourceRow, true),
              marker(c.puzzle.sinkRow, false),
              for (var i = 0; i < n * n; i++)
                Positioned(
                  left: half + (i % n) * cs,
                  top: (i ~/ n) * cs,
                  width: cs,
                  height: cs,
                  child: GestureDetector(
                    onTap: () => c.rotate(i),
                    child: Container(
                      margin: EdgeInsets.all(cs * 0.035),
                      decoration: BoxDecoration(
                        color: hinted.contains(i)
                            ? ZenColors.amber.withValues(alpha: 0.3)
                            : c.wet.contains(i)
                            ? ZenColors.jade.withValues(alpha: 0.08)
                            : scheme.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(cs * 0.2),
                      ),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          AnimatedRotation(
                            turns: c.taps[i] / 4,
                            duration: const Duration(milliseconds: 160),
                            curve: Curves.easeOut,
                            child: CustomPaint(
                              painter: _PipePainter(
                                mask: start[i],
                                color: c.wet.contains(i)
                                    ? ZenColors.jade
                                    : scheme.outline,
                              ),
                            ),
                          ),
                          if (c.puzzle.checkpoints.contains(i))
                            Center(
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                width: cs * 0.42,
                                height: cs * 0.42,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: scheme.surfaceContainerHighest,
                                  border: Border.all(
                                    color: scheme.surfaceContainerLowest,
                                    width: cs * 0.05,
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  width: cs * 0.18,
                                  height: cs * 0.18,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: c.wet.contains(i)
                                        ? ZenColors.jade
                                        : const Color(0xFFEDEDEF),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _PipePainter extends CustomPainter {
  _PipePainter({required this.mask, required this.color});

  final int mask;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final w = size.width * 0.22;
    final paint = Paint()
      ..color = color
      ..strokeWidth = w
      ..strokeCap = StrokeCap.butt;
    final ends = {
      Dir.n: Offset(c.dx, 0),
      Dir.e: Offset(size.width, c.dy),
      Dir.s: Offset(c.dx, size.height),
      Dir.w: Offset(0, c.dy),
    };
    var arms = 0;
    for (final d in Dir.all) {
      if (mask & d != 0) {
        canvas.drawLine(c, ends[d]!, paint);
        arms++;
      }
    }
    canvas.drawCircle(c, w / 2, paint);
    if (arms == 1) canvas.drawCircle(c, w * 0.9, paint);
  }

  @override
  bool shouldRepaint(_PipePainter old) =>
      old.mask != mask || old.color != color;
}

class _EndPainter extends CustomPainter {
  _EndPainter({required this.source, required this.wet});

  final bool source;
  final bool wet;

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height / 2;
    final r = math.min(size.width, size.height) * 0.36;
    if (source) {
      // Source : un anneau jade relié au plateau.
      final o = Offset(size.width * 0.45, cy);
      canvas.drawLine(
        o,
        Offset(size.width, cy),
        Paint()
          ..color = ZenColors.jade
          ..strokeWidth = size.height * 0.22,
      );
      canvas.drawCircle(o, r, Paint()..color = ZenColors.jade);
      canvas.drawCircle(o, r * 0.45, Paint()..color = const Color(0xFF141417));
    } else {
      // Arrivée : un losange ambre, qui s'allume quand l'eau l'atteint.
      final o = Offset(size.width * 0.55, cy);
      canvas.drawLine(
        Offset(0, cy),
        o,
        Paint()
          ..color = wet ? ZenColors.jade : const Color(0xFF55555E)
          ..strokeWidth = size.height * 0.22,
      );
      final d = r * 1.1;
      final diamond = Path()
        ..moveTo(o.dx, o.dy - d)
        ..lineTo(o.dx + d, o.dy)
        ..lineTo(o.dx, o.dy + d)
        ..lineTo(o.dx - d, o.dy)
        ..close();
      canvas.drawPath(
        diamond,
        Paint()..color = wet ? ZenColors.jade : ZenColors.amber,
      );
      canvas.drawPath(
        diamond,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.16
          ..strokeJoin = StrokeJoin.round
          ..color = const Color(0xFF141417),
      );
    }
  }

  @override
  bool shouldRepaint(_EndPainter old) => old.wet != wet;
}
