import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/engine/game_controller.dart';
import '../../../core/engine/game_session.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/game_scaffold.dart';
import '../../../core/widgets/puzzle_loader.dart';
import '../../../core/widgets/zen_ui.dart';
import '../engine/pipes_engine.dart';
import '../state/pipes_controller.dart';
import '../state/pipes_flow.dart';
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
              Flexible(
                child: Text(
                  'Étapes ${steps.where(_c.wet.contains).length} / ${steps.length}',
                  style: muted,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 12),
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
    board: ListenableBuilder(
      listenable: _c,
      builder: (context, _) => _Board(c: _c),
    ),
  );
}

/// Plateau : un seul `AnimationController` fait couler le liquide et jouer la
/// vague de victoire ; tout est peint par un seul painter.
class _Board extends StatefulWidget {
  const _Board({required this.c});

  final PipesController c;

  @override
  State<_Board> createState() => _BoardState();
}

class _BoardState extends State<_Board> with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  )..addListener(_step);
  final Stopwatch _clock = Stopwatch()..start();
  late final PipesFlowModel _flow = PipesFlowModel(
    size: widget.c.size,
    sourceCell: widget.c.puzzle.sourceCell,
    sinkCell: widget.c.puzzle.sinkCell,
  );
  late final List<double> _turnStart = List.filled(
    widget.c.size * widget.c.size,
    -10,
  );
  late final List<int> _seenTaps = List.of(widget.c.taps);
  double _last = 0;

  /// Fin de la rotation de tuile la plus récente (le ticker reste actif
  /// jusque-là, puis s'arrête tant que rien ne coule).
  double _busyUntil = 0;
  PipesWave? _wave;
  bool _won = false;
  bool _reduced = false;
  bool _ready = false;

  PipesController get _c => widget.c;
  double get _now => _clock.elapsedMicroseconds / 1e6;

  @override
  void initState() {
    super.initState();
    _c.addListener(_onGame);
    _syncTarget();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
    if (_reduced) {
      _anim.stop();
      _flow.settle();
    } else if (!_anim.isAnimating) {
      _last = _now;
      _anim.repeat();
    }
    if (!_ready) {
      _ready = true;
      // Partie reprise : le liquide est déjà en place, sans remplissage.
      _flow.settle();
    }
  }

  @override
  void dispose() {
    _c.removeListener(_onGame);
    _anim.dispose();
    super.dispose();
  }

  void _syncTarget() {
    _flow.setTarget(
      PipesEngine.flowEntries(_c.size, _c.masks, _c.puzzle.sourceCell),
      sinkOpen: _c.masks[_c.puzzle.sinkCell] & Dir.e != 0,
    );
  }

  void _onGame() {
    for (var i = 0; i < _seenTaps.length; i++) {
      if (_seenTaps[i] != _c.taps[i]) {
        _seenTaps[i] = _c.taps[i];
        _turnStart[i] = _reduced ? -10 : _now;
        if (!_reduced) _busyUntil = _now + 0.25;
      }
    }
    _syncTarget();
    if (_reduced) {
      _flow.settle();
    } else {
      _wake();
    }
    if (_c.status == GameStatus.won && !_won) {
      _won = true;
      if (!_reduced) {
        // Le liquide rejoint vite l'arrivée ; la vague part ensuite.
        _flow.boost();
        _wake();
      }
    }
  }

  /// Relance le ticker s'il était à l'arrêt.
  void _wake() {
    if (_anim.isAnimating) return;
    _last = _now;
    _anim.repeat();
  }

  void _step() {
    final now = _now;
    final moved = _flow.tick(math.min(now - _last, 0.1));
    _last = now;
    if (_won && _wave == null && _flow.sinkFull) {
      final path = _flow.pathToSink();
      _wave = (
        index: {for (var k = 0; k < path.length; k++) path[k]: k},
        start: now,
      );
    }
    // Plus rien à animer une fois la vague passée.
    final w = _wave;
    if (w != null && now - w.start > pipesWaveSeconds + 0.2) _anim.stop();
    // Au repos (liquide stable, aucune rotation, pas de victoire en cours) :
    // le ticker s'arrête jusqu'au prochain changement.
    if (!moved && !_won && now > _busyUntil) _anim.stop();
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
            onTapDown: (d) => _tap(d.localPosition, cs),
            child: RepaintBoundary(
              child: CustomPaint(
                size: Size(box.maxWidth, box.maxHeight),
                painter: PipesBoardPainter(
                  size: n,
                  masks: _c.masks,
                  flow: _flow,
                  checkpoints: _c.puzzle.checkpoints.toSet(),
                  hinted: _c.hint?.cells.toSet() ?? const <int>{},
                  sourceRow: _c.puzzle.sourceRow,
                  sinkRow: _c.puzzle.sinkRow,
                  turnStart: _turnStart,
                  time: () => _now,
                  wave: () => _wave,
                  scheme: scheme,
                  repaint: Listenable.merge([_anim, _c]),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
