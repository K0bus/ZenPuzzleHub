import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/engine/game_controller.dart';
import '../../../core/engine/game_session.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/effects_clock.dart';
import '../../../core/widgets/game_scaffold.dart';
import '../../../core/widgets/puzzle_loader.dart';
import '../../../core/widgets/zen_ui.dart';
import '../engine/pipes_engine.dart';
import '../state/pipes_controller.dart';
import '../state/pipes_flow.dart';
import 'pipes_effects.dart';
import 'pipes_painter.dart';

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
  late final PipesController _c = PipesController(widget.puzzle)
    ..resume(widget.session.saved);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GameScaffold(
    session: widget.session,
    controller: _c,
    winDelay: const Duration(milliseconds: 2400),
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
              if (steps.isNotEmpty) ...[
                Flexible(
                  child: Text(
                    'Étapes ${steps.where(_c.wet.contains).length} / ${steps.length}',
                    style: muted,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Flexible(
                child: Text(
                  reached ? 'Arrivée atteinte' : 'Arrivée à atteindre',
                  style: muted,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ],
      );
    },
    help: "Touche une tuile pour la tourner : relie la source à l'arrivée",
    actions: () => [
      GameAction(
        icon: Icons.undo_rounded,
        label: 'Annuler',
        onTap: _c.canUndo ? _c.undo : null,
      ),
    ],
    board: ListenableBuilder(
      listenable: _c,
      builder: (context, _) => _Board(c: _c),
    ),
  );
}

/// Plateau : une seule horloge ([EffectsClock]) fait couler le liquide et
/// jouer la vague de victoire ; tout est peint par un seul painter.
class _Board extends StatefulWidget {
  const _Board({required this.c});

  final PipesController c;

  @override
  State<_Board> createState() => _BoardState();
}

class _BoardState extends State<_Board> with SingleTickerProviderStateMixin {
  late final EffectsClock _clock = EffectsClock(this)
    ..continuous = () => _moving || _won && _fx.waveIndex == null;
  late final PipesEffects _fx = PipesEffects(_clock, widget.c);
  late final PipesFlowModel _flow = PipesFlowModel(
    size: widget.c.size,
    sourceCell: widget.c.puzzle.sourceCell,
    sinkCell: widget.c.puzzle.sinkCell,
  );

  /// Quarts de tour déjà animés (copiés dès l'ouverture, pas au premier coup).
  late final List<int> _seenTaps;

  /// Date (horloge maîtresse) du dernier pas d'écoulement.
  double _last = 0;

  /// Vrai tant que le liquide bouge : le ticker reste alors actif.
  bool _moving = false;
  bool _won = false;
  bool _ready = false;

  PipesController get _c => widget.c;

  @override
  void initState() {
    super.initState();
    _seenTaps = List.of(_c.taps);
    _c.addListener(_onGame);
    _clock.addListener(_step);
    _syncTarget();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _clock.enabled = !MediaQuery.disableAnimationsOf(context);
    if (!_clock.enabled) _flow.settle();
    if (!_ready) {
      _ready = true;
      // Partie reprise : le liquide est déjà en place, sans remplissage.
      _flow.settle();
    }
  }

  @override
  void dispose() {
    _c.removeListener(_onGame);
    _clock.removeListener(_step);
    _clock.dispose();
    super.dispose();
  }

  void _syncTarget() {
    _flow.setTarget(
      PipesEngine.flowEntries(_c.size, _c.masks, _c.puzzle.sourceCell),
      sinkOpen: _c.masks[_c.puzzle.sinkCell] & Dir.e != 0,
    );
  }

  void _onGame() {
    final on = _clock.enabled;
    // Le ticker redémarre depuis l'horloge figée : pas de saut de temps.
    if (!_clock.isAnimating) _last = _clock.now;
    for (var i = 0; i < _seenTaps.length; i++) {
      if (_seenTaps[i] != _c.taps[i]) {
        _fx.turnBack[i] = _c.taps[i] < _seenTaps[i];
        _seenTaps[i] = _c.taps[i];
        if (on) {
          _fx.turnAt[i] = _clock.now;
          _clock.schedule(_clock.after(pipesTurnSeconds + 0.02));
        }
      }
    }
    _syncTarget();
    if (!on) {
      _flow.settle();
      return;
    }
    _moving = true;
    if (_c.status == GameStatus.won && !_won) {
      _won = true;
      // Le liquide rejoint vite l'arrivée ; la vague part ensuite.
      _flow.boost();
    }
    _clock.wake();
  }

  /// Avance l'écoulement à chaque image de l'horloge ; lance la vague de
  /// victoire dès que le liquide atteint l'arrivée.
  void _step() {
    final now = _clock.now;
    _moving = _flow.tick(math.min(now - _last, 0.1));
    _last = now;
    if (_won && _fx.waveIndex == null && _flow.sinkFull) {
      final path = _flow.pathToSink();
      _fx.waveIndex = {for (var k = 0; k < path.length; k++) path[k]: k};
      _fx.wonAt = now;
      _clock.schedule(now + pipesWaveSeconds + 0.2);
    }
  }

  void _tap(Offset p, double cs) {
    final n = _c.size;
    final col = ((p.dx - cs / 2) / cs).floor(), row = (p.dy / cs).floor();
    if (col < 0 || col >= n || row < 0 || row >= n) return;
    _c.rotate(row * n + col);
  }

  @override
  Widget build(BuildContext context) {
    final n = _c.size;
    final scheme = Theme.of(context).colorScheme;
    return AspectRatio(
      aspectRatio: (n + 1) / n,
      child: LayoutBuilder(
        builder: (context, box) {
          final cs = box.maxWidth / (n + 1);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            // Le lecteur d'écran passe par les tuiles du peintre.
            excludeFromSemantics: true,
            onTapDown: (d) => _tap(d.localPosition, cs),
            child: RepaintBoundary(
              child: CustomPaint(
                size: Size(box.maxWidth, box.maxHeight),
                painter: PipesBoardPainter(
                  c: _c,
                  fx: _fx,
                  flow: _flow,
                  scheme: scheme,
                  onTapCell: _c.rotate,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
