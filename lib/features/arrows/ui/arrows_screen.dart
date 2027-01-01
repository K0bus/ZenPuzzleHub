import 'package:material_ui/material_ui.dart';

import '../../../core/engine/game_session.dart';
import '../../../core/widgets/game_scaffold.dart';
import '../../../core/widgets/puzzle_loader.dart';
import '../../../core/widgets/zen_ui.dart';
import '../engine/arrows_engine.dart';
import '../state/arrows_controller.dart';
import 'arrows_painting.dart';

class ArrowsScreen extends StatelessWidget {
  const ArrowsScreen({super.key, required this.session});

  final GameSession session;

  @override
  Widget build(BuildContext context) => PuzzleLoader<ArrowsPuzzle>(
    session: session,
    generate: ArrowsEngine.generate,
    builder: (context, p) => _ArrowsGame(session: session, puzzle: p),
  );
}

class _ArrowsGame extends StatefulWidget {
  const _ArrowsGame({required this.session, required this.puzzle});

  final GameSession session;
  final ArrowsPuzzle puzzle;

  @override
  State<_ArrowsGame> createState() => _ArrowsGameState();
}

class _ArrowsGameState extends State<_ArrowsGame>
    with TickerProviderStateMixin {
  late final ArrowsController _c = ArrowsController(widget.puzzle);

  /// Flèches en train de sortir, avec leur animation.
  final Map<int, AnimationController> _leaving = {};
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
  );

  void _tap(int cell) {
    final id = _c.occupied[cell];
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (_c.tapCell(cell)) {
      if (reduce) return;
      final anim = AnimationController(
        vsync: this,
        duration: Duration(milliseconds: 420 + 30 * _c.size),
      );
      _leaving[id] = anim;
      anim.forward().whenComplete(() {
        if (!mounted) return;
        setState(() => _leaving.remove(id)?.dispose());
      });
      setState(() {});
    } else if (id != -1 && !reduce) {
      _shake.forward(from: 0);
    }
  }

  @override
  void dispose() {
    for (final a in _leaving.values) {
      a.dispose();
    }
    _shake.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GameScaffold(
    session: widget.session,
    controller: _c,
    frame: BoardFrame.fill,
    winDelay: const Duration(milliseconds: 1100),
    livesStyle: LivesStyle.bar,
    help: 'Touche une flèche libre pour la retirer',
    progress: (_) => ProgressLine(
      label: '${_c.left} flèches',
      value: 1 - _c.left / _c.puzzle.arrows.length,
    ),
    board: LayoutBuilder(
      builder: (context, box) {
        final view = ArrowsView(widget.puzzle, box.biggest);
        return GestureDetector(
          onTapUp: (d) {
            final cell = view.cellAt(d.localPosition, _c.occupied);
            if (cell != null) _tap(cell);
          },
          child: AnimatedBuilder(
            animation: Listenable.merge([_c, _shake, ..._leaving.values]),
            builder: (context, _) => CustomPaint(
              size: view.size,
              painter: _ArrowsPainter(
                view: view,
                c: _c,
                dot: Theme.of(context).colorScheme.outline,
                leaving: {
                  for (final e in _leaving.entries) e.key: e.value.value,
                },
                shake: _shake.value,
              ),
            ),
          ),
        );
      },
    ),
  );
}

class _ArrowsPainter extends CustomPainter {
  _ArrowsPainter({
    required this.view,
    required this.c,
    required this.dot,
    required this.leaving,
    required this.shake,
  });

  final ArrowsView view;
  final ArrowsController c;
  final Color dot;
  final Map<int, double> leaving;
  final double shake;

  @override
  void paint(Canvas canvas, Size size) => view.paint(
    canvas,
    dot: dot,
    removed: c.removed,
    leaving: leaving,
    blocked: c.blocked,
    shake: shake,
    hinted: c.hint?.cells.toSet() ?? const {},
  );

  @override
  bool shouldRepaint(_ArrowsPainter old) => true;
}
