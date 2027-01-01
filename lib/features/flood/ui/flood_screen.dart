import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/engine/game_controller.dart';
import '../../../core/engine/game_session.dart';
import '../../../core/settings/app_settings.dart';
import '../../../core/storage/prefs_store.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/effects_clock.dart';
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

  late final FloodController _c = FloodController(widget.puzzle)
    ..resume(widget.session.saved);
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

  /// Formes affichées : bouton du jeu ou réglage global de l'application.
  bool _shapesOn(WidgetRef ref) => _shapes || ref.watch(shapesProvider);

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
        builder: (context, ref, _) => _Board(c: _c, shapes: _shapesOn(ref)),
      ),
    ),
    bottom: ListenableBuilder(
      listenable: _c,
      builder: (context, _) => Consumer(
        builder: (context, ref, _) => _Palette(c: _c, shapes: _shapesOn(ref)),
      ),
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
  // victoire (vague de gaps ~2 s). L'annulation n'a besoin que d'un fondu.
  static const _moveSeconds = 0.6;
  static const _winSeconds = 2.6;

  late final EffectsClock _clock = EffectsClock(this);
  final FloodEffects _fx = FloodEffects();
  int _seen = 0;

  FloodController get _c => widget.c;

  @override
  void initState() {
    super.initState();
    // Instantané initial : aucune animation à l'ouverture.
    _seen = _c.revision;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _clock.enabled = !MediaQuery.disableAnimationsOf(context);
  }

  @override
  void didUpdateWidget(_Board old) {
    super.didUpdateWidget(old);
    if (_seen != _c.revision) {
      _seen = _c.revision;
      final seconds = _c.status == GameStatus.won ? _winSeconds : _moveSeconds;
      _fx.moveAt = _clock.now;
      _clock.schedule(_clock.now + seconds);
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 1,
    child: RepaintBoundary(
      child: CustomPaint(
        painter: FloodBoardPainter(
          c: _c,
          clock: _clock,
          fx: _fx,
          shapes: widget.shapes,
          anchor: Theme.of(context).colorScheme.onSurface,
          repaint: Listenable.merge([_c, _clock]),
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
                semanticLabel: [
                  floodNames[k],
                  if (current) 'couleur de la zone',
                  if (hinted == k) 'indice',
                ].join(', '),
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
