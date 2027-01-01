import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/engine/game_session.dart';
import '../../../core/settings/app_settings.dart';
import '../../../core/widgets/effects_clock.dart';
import '../../../core/widgets/game_scaffold.dart';
import '../../../core/widgets/puzzle_loader.dart';
import '../engine/colorsort_engine.dart';
import '../state/colorsort_controller.dart';
import '../state/colorsort_prefs.dart';
import 'colorsort_effects.dart';
import 'colorsort_painter.dart';

class ColorSortScreen extends StatelessWidget {
  const ColorSortScreen({super.key, required this.session});

  final GameSession session;

  @override
  Widget build(BuildContext context) => PuzzleLoader<ColorSortPuzzle>(
    session: session,
    generate: ColorSortEngine.generate,
    builder: (context, p) => _ColorSortGame(session: session, puzzle: p),
  );
}

class _ColorSortGame extends ConsumerStatefulWidget {
  const _ColorSortGame({required this.session, required this.puzzle});

  final GameSession session;
  final ColorSortPuzzle puzzle;

  @override
  ConsumerState<_ColorSortGame> createState() => _ColorSortGameState();
}

class _ColorSortGameState extends ConsumerState<_ColorSortGame> {
  late final ColorSortController _c = ColorSortController(widget.puzzle)
    ..resume(widget.session.saved);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final localShapes = ref.watch(colorSortShapesProvider);
    // Le réglage global (Réglages) s'ajoute au bouton local, sans le toucher.
    final shapes = localShapes || ref.watch(shapesProvider);
    return GameScaffold(
      session: widget.session,
      controller: _c,
      // Dernier versement (0,34 s + 0,1 s par unité, 0,9 s au plus) puis
      // vague de victoire de 2,2 s : la fenêtre de fin attend la fin visible.
      winDelay: Duration(
        milliseconds:
            (ColorSortEffects.pourDuration(_c.capacity) * 1000).round() +
            (ColorSortEffects.winDuration * 1000).round(),
      ),
      help: 'Touche un tube, puis celui où verser',
      actions: () => [
        GameAction(
          icon: Icons.undo_rounded,
          label: 'Annuler',
          onTap: _c.canUndo ? _c.undo : null,
        ),
        GameAction(
          icon: Icons.add_rounded,
          label: 'Tube',
          onTap: _c.extraUsed ? null : _c.addTube,
        ),
        GameAction(
          icon: Icons.interests_outlined,
          label: 'Formes',
          active: localShapes,
          onTap: ref.read(colorSortShapesProvider.notifier).toggle,
        ),
      ],
      frame: BoardFrame.fill,
      board: ListenableBuilder(
        listenable: _c,
        builder: (context, _) => _Board(c: _c, shapes: shapes),
      ),
    );
  }
}

/// Un seul painter dessine tubes, liquide et filet ; une seule horloge
/// ([EffectsClock]) anime la levée, le versement et la victoire, et s'arrête
/// quand tout est posé.
class _Board extends StatefulWidget {
  const _Board({required this.c, required this.shapes});

  final ColorSortController c;
  final bool shapes;

  @override
  State<_Board> createState() => _BoardState();
}

class _BoardState extends State<_Board> with SingleTickerProviderStateMixin {
  late final EffectsClock _clock;
  late final ColorSortEffects _fx;
  Size _size = Size.zero;

  ColorSortController get _c => widget.c;

  @override
  void initState() {
    super.initState();
    _clock = EffectsClock(this);
    _fx = ColorSortEffects(_c, _clock);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // « Réduire les animations » : tout s'affiche directement, sans mouvement.
    _clock.enabled = !MediaQuery.disableAnimationsOf(context);
  }

  @override
  void dispose() {
    _fx.dispose();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, box) {
        _size = Size(
          box.maxWidth.isFinite ? box.maxWidth : 320,
          box.maxHeight.isFinite ? box.maxHeight : 420,
        );
        return SizedBox(
          width: _size.width,
          height: _size.height,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            // Chaque tube a son propre bouton (voir le painter).
            excludeFromSemantics: true,
            onTapDown: (d) {
              final i = SortLayout(
                _size,
                _c.tubes.length,
                _c.capacity,
              ).tubeAt(d.localPosition);
              if (i != null) _fx.tap(i);
            },
            // Le painter lit l'état à chaque image (controller + horloge) :
            // aucune valeur d'animation n'est figée à sa construction.
            child: RepaintBoundary(
              child: CustomPaint(
                size: _size,
                painter: ColorSortPainter(
                  c: _c,
                  fx: _fx,
                  scheme: scheme,
                  shapes: widget.shapes,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
