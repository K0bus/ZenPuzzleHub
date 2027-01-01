import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/engine/game_controller.dart';
import '../../../core/engine/game_session.dart';
import '../../../core/settings/app_settings.dart';
import '../../../core/storage/prefs_store.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/game_scaffold.dart';
import '../../../core/widgets/pressable.dart';
import '../../../core/widgets/puzzle_loader.dart';
import '../../../core/widgets/zen_ui.dart';
import '../engine/flood_engine.dart';
import '../state/flood_controller.dart';
import 'flood_painter.dart';

class FloodScreen extends StatelessWidget {
  const FloodScreen({super.key, required this.session});

  final GameSession session;

  @override
  Widget build(BuildContext context) => PuzzleLoader<FloodPuzzle>(
    session: session,
    generate: FloodEngine.generate,
    synchronous: true,
    builder: (context, p) => _FloodGame(session: session, puzzle: p),
  );
}

class _FloodGame extends StatefulWidget {
  const _FloodGame({required this.session, required this.puzzle});

  final GameSession session;
  final FloodPuzzle puzzle;

  @override
  State<_FloodGame> createState() => _FloodGameState();
}

class _FloodGameState extends State<_FloodGame> {
  static const _prefKey = 'flood.shapes';

  late final FloodController _c = FloodController(widget.puzzle);
  bool _shapes = false;

  @override
  void initState() {
    super.initState();
    final json = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(prefsStoreProvider).readJson(_prefKey);
    _shapes = json?['on'] == true;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _toggleShapes() {
    setState(() => _shapes = !_shapes);
    ProviderScope.containerOf(
      context,
      listen: false,
    ).read(prefsStoreProvider).writeJson(_prefKey, {'on': _shapes});
  }

  @override
  Widget build(BuildContext context) => GameScaffold(
    session: widget.session,
    controller: _c,
    // Fin visible de la vague de victoire (diagonale la plus lointaine
    // comprise) + une petite marge.
    winDelay: Duration(
      milliseconds:
          ((floodWinStart + 2 * (widget.puzzle.size - 1) * 0.035 + 0.5) * 1000)
              .round() +
          100,
    ),
    progress: (context) => ProgressLine(
      label: 'Coups',
      value: (_c.movesLeft / _c.puzzle.budget).clamp(0.0, 1.0),
      color: ZenColors.jade,
      trailing: '${_c.moves} / ${_c.puzzle.budget}',
    ),
    help: 'Choisis une couleur : la zone du coin l’absorbe',
    actions: () => [
      GameAction(
        icon: Icons.undo_rounded,
        label: 'Annuler',
        onTap: _c.canUndo ? _c.undo : null,
      ),
      GameAction(
        icon: Icons.category_outlined,
        label: 'Formes',
        onTap: _toggleShapes,
        active: _shapes,
      ),
    ],
    board: ListenableBuilder(
      listenable: Listenable.merge([_c]),
      builder: (context, _) => Consumer(
        builder: (context, ref, _) =>
            _Board(c: _c, shapes: _shapes || ref.watch(shapesProvider)),
      ),
    ),
    bottom: ListenableBuilder(
      listenable: _c,
      builder: (context, _) => _Palette(c: _c, shapes: _shapes),
    ),
  );
}

class _Board extends StatefulWidget {
  const _Board({required this.c, required this.shapes});

  final FloodController c;
  final bool shapes;

  @override
  State<_Board> createState() => _BoardState();
}

class _BoardState extends State<_Board> with SingleTickerProviderStateMixin {
  // Courte tant que la partie continue (la vague dure ~0,5 s), longue pour la
  // victoire (vague de gaps ~2 s).
  static const _moveDuration = Duration(milliseconds: 600);
  static const _winDuration = Duration(milliseconds: 2600);

  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: _moveDuration,
  );
  int _seen = 0;
  bool _reduced = false;

  FloodController get _c => widget.c;

  @override
  void initState() {
    super.initState();
    _seen = _c.revision;
    _anim.value = 1;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
    if (_reduced) _anim.value = 1;
  }

  @override
  void didUpdateWidget(_Board old) {
    super.didUpdateWidget(old);
    if (_seen != _c.revision) {
      _seen = _c.revision;
      if (_reduced) {
        _anim.value = 1;
      } else {
        // L'annulation n'a besoin que d'un court fondu.
        _anim.duration = _c.status == GameStatus.won
            ? _winDuration
            : _moveDuration;
        _anim.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 1,
    child: RepaintBoundary(
      child: CustomPaint(
        painter: FloodBoardPainter(
          size: _c.size,
          cells: _c.cells,
          previous: _c.previous,
          wave: _c.wave,
          time: () => _anim.value * _anim.duration!.inMilliseconds / 1000,
          won: _c.status == GameStatus.won,
          shapes: widget.shapes,
          region: FloodEngine.region(_c.cells, _c.size).toSet(),
          anchor: Theme.of(context).colorScheme.onSurface,
          repaint: _anim,
        ),
      ),
    ),
  );
}

class _Palette extends StatelessWidget {
  const _Palette({required this.c, required this.shapes});

  final FloodController c;
  final bool shapes;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hinted = c.hint?.cells.firstOrNull;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        for (var k = 0; k < c.puzzle.colors; k++)
          Builder(
            builder: (context) {
              final current = c.currentColor == k;
              final locked = c.isOver;
              return Pressable(
                haptic: false,
                semanticLabel: floodNames[k],
                onTap: current || locked ? null : () => c.play(k),
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 160),
                  opacity: current || locked ? 0.35 : 1,
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: floodColors[k],
                      borderRadius: BorderRadius.circular(16),
                      border: hinted == k
                          ? Border.all(color: scheme.onSurface, width: 3)
                          : null,
                    ),
                    child: shapes
                        ? CustomPaint(painter: _ShapePainter(k))
                        : null,
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}

class _ShapePainter extends CustomPainter {
  _ShapePainter(this.color);

  final int color;

  @override
  void paint(Canvas canvas, Size size) => paintFloodShape(
    canvas,
    color,
    size.center(Offset.zero),
    size.width * 0.2,
    Paint()..color = const Color(0x8C1C1C21),
  );

  @override
  bool shouldRepaint(_ShapePainter old) => old.color != color;
}
