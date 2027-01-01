import 'package:flutter/semantics.dart';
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
  late final ArrowsController _c = ArrowsController(widget.puzzle)
    ..resume(widget.session.saved);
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
          // Le lecteur d'écran passe par les cases du peintre.
          excludeFromSemantics: true,
          onTapUp: (d) {
            final cell = view.cellAt(d.localPosition, _c.occupied);
            if (cell != null) _tap(cell);
          },
          child: RepaintBoundary(
            // Reconstruit à chaque coup pour les libellés d'accessibilité.
            child: ListenableBuilder(
              listenable: _c,
              builder: (context, _) => CustomPaint(
                size: view.size,
                painter: _ArrowsPainter(
                  view: view,
                  c: _c,
                  fx: _fx,
                  dot: Theme.of(context).colorScheme.outline,
                  onTapCell: _tap,
                ),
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
    required this.onTapCell,
  }) : super(repaint: Listenable.merge([c, fx.clock]));

  final ArrowsView view;
  final ArrowsController c;
  final ArrowsEffects fx;
  final Color dot;

  /// Action du lecteur d'écran sur une case.
  final ValueChanged<int> onTapCell;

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
  SemanticsBuilderCallback get semanticsBuilder => (_) {
    final side = view.cell;
    return [
      for (var i = 0; i < c.occupied.length; i++)
        if (c.puzzle.heights[i] > 0)
          CustomPainterSemantics(
            key: ValueKey(i),
            rect: Rect.fromCenter(
              center: view.center(i),
              width: side,
              height: side,
            ),
            properties: SemanticsProperties(
              label: arrowCellLabel(c, i),
              button: c.occupied[i] != -1,
              textDirection: TextDirection.ltr,
              onTap: c.occupied[i] == -1 ? null : () => onTapCell(i),
            ),
          ),
    ];
  };

  @override
  bool shouldRebuildSemantics(_ArrowsPainter old) => true;

  @override
  bool shouldRepaint(_ArrowsPainter old) =>
      old.view != view || old.dot != dot || old.fx != fx;
}

/// Ce que le lecteur d'écran annonce pour la case [i].
@visibleForTesting
String arrowCellLabel(ArrowsController c, int i) {
  const ways = ['le haut', 'la droite', 'le bas', 'la gauche'];
  final n = c.size, id = c.occupied[i];
  final place = 'Ligne ${i ~/ n + 1}, colonne ${i % n + 1}';
  if (id == -1) return '$place, vide';
  final a = c.arrow(id);
  return [
    place,
    a.head == i ? 'pointe de flèche' : 'corps de flèche',
    'vers ${ways[a.dir]}',
    if (c.blocked == id) 'bloquée',
    if (c.hint?.cells.contains(i) ?? false) 'indice',
  ].join(', ');
}
