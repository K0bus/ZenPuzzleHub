import 'package:material_ui/material_ui.dart';

import '../../../core/engine/game_controller.dart';
import '../../../core/engine/game_session.dart';
import '../../../core/widgets/effects_clock.dart';
import '../../../core/widgets/game_scaffold.dart';
import '../../../core/widgets/puzzle_loader.dart';
import '../../../core/widgets/zen_ui.dart';
import '../engine/arrows_engine.dart';
import '../state/arrows_controller.dart';
import 'arrows_effects.dart';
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
    with SingleTickerProviderStateMixin {
  late final ArrowsController _c = ArrowsController(widget.puzzle);
  late final EffectsClock _clock = EffectsClock(this)
    ..continuous = () => _c.hint != null;
  late final ArrowsEffects _fx = ArrowsEffects(_clock, widget.puzzle.size);
  bool _won = false;

  @override
  void initState() {
    super.initState();
    _c.addListener(_onGame);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // « Réduire les animations » : sortie instantanée, rien ne bouge.
    _clock.enabled = !MediaQuery.disableAnimationsOf(context);
  }

  void _onGame() {
    _fx.hinted = _c.hint?.cells.toSet() ?? const {};
    if (_c.status == GameStatus.won && !_won) {
      _won = true;
      _fx.win();
    }
    _clock.wake();
  }

  void _tap(int cell) {
    final id = _c.occupied[cell];
    if (_c.tapCell(cell)) {
      _fx.leave(id);
    } else if (id != -1) {
      _fx.block();
    }
  }

  @override
  void dispose() {
    _c.removeListener(_onGame);
    _clock.dispose();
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
          child: RepaintBoundary(
            child: CustomPaint(
              size: view.size,
              painter: _ArrowsPainter(
                view: view,
                c: _c,
                fx: _fx,
                dot: Theme.of(context).colorScheme.outline,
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
    required this.fx,
    required this.dot,
  }) : super(repaint: Listenable.merge([c, fx.clock]));

  final ArrowsView view;
  final ArrowsController c;
  final ArrowsEffects fx;
  final Color dot;

  @override
  void paint(Canvas canvas, Size size) {
    // Les flèches qui sortent ne débordent pas du plateau.
    canvas.clipRect(Offset.zero & size);
    view.paint(
      canvas,
      dot: dot,
      removed: c.removed,
      leaveOf: fx.leavePhase,
      blocked: c.blocked,
      shake: fx.shakePhase,
      hinted: fx.hinted,
      hintPulse: fx.hintPulse,
      dotPulse: fx.winning ? fx.winPulse : null,
    );
  }

  @override
  bool shouldRepaint(_ArrowsPainter old) =>
      old.view != view || old.dot != dot || old.fx != fx;
}
