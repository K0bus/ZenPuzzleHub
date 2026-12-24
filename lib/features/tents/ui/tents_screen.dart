import 'package:material_ui/material_ui.dart';

import '../../../core/engine/game_session.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/game_scaffold.dart';
import '../../../core/widgets/puzzle_loader.dart';
import '../../../core/widgets/zen_ui.dart';
import '../engine/tents_engine.dart';
import '../state/tents_controller.dart';
import 'tents_glyphs.dart';

class TentsScreen extends StatelessWidget {
  const TentsScreen({super.key, required this.session});

  final GameSession session;

  @override
  Widget build(BuildContext context) => PuzzleLoader<TentsPuzzle>(
    session: session,
    generate: TentsEngine.generate,
    synchronous: true,
    builder: (context, p) => _TentsGame(session: session, puzzle: p),
  );
}

class _TentsGame extends StatefulWidget {
  const _TentsGame({required this.session, required this.puzzle});

  final GameSession session;
  final TentsPuzzle puzzle;

  @override
  State<_TentsGame> createState() => _TentsGameState();
}

class _TentsGameState extends State<_TentsGame> {
  late final TentsController _c = TentsController(widget.puzzle);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GameScaffold(
    session: widget.session,
    controller: _c,
    help: 'Touche : tente · encore : herbe · glisse pour semer de l’herbe',
    progress: (_) => ProgressLine(
      label: '${_c.tents.length} / ${widget.puzzle.treeCount} tentes',
      value: _c.tents.length / widget.puzzle.treeCount,
    ),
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

class _Board extends StatelessWidget {
  const _Board({required this.c});

  final TentsController c;

  @override
  Widget build(BuildContext context) {
    final n = c.size;
    final scheme = Theme.of(context).colorScheme;
    final hinted = c.hint?.cells.toSet() ?? const <int>{};
    final dur = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 260);
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, box) {
          final cs = box.maxWidth / (n + 1);
          int? cellAt(Offset p) {
            final col = (p.dx / cs).floor(), row = (p.dy / cs).floor();
            if (col < 0 || row < 0 || col >= n || row >= n) return null;
            return row * n + col;
          }

          int? down;
          return Stack(
            children: [
              // Nombres de colonnes.
              for (var col = 0; col < n; col++)
                Positioned(
                  left: cs * col,
                  top: 0,
                  width: cs,
                  height: cs,
                  child: _Count(
                    value: c.puzzle.colCounts[col],
                    done: c.colDone(col),
                    over: c.colOver(col),
                    dur: dur,
                  ),
                ),
              for (var row = 0; row < n; row++)
                Positioned(
                  left: cs * n,
                  top: cs * (row + 1),
                  width: cs,
                  height: cs,
                  child: _Count(
                    value: c.puzzle.rowCounts[row],
                    done: c.rowDone(row),
                    over: c.rowOver(row),
                    dur: dur,
                  ),
                ),
              Positioned(
                left: 0,
                top: cs,
                width: cs * n,
                height: cs * n,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanDown: (d) => down = cellAt(d.localPosition),
                  onTapUp: (d) {
                    final i = cellAt(d.localPosition);
                    if (i != null) c.tap(i);
                  },
                  onPanStart: (_) {
                    final i = down;
                    if (i != null) c.dragStart(i);
                  },
                  onPanUpdate: (d) {
                    final i = cellAt(d.localPosition);
                    if (i != null) c.dragOver(i);
                  },
                  onPanEnd: (_) => c.dragEnd(),
                  onPanCancel: () {},
                  child: Column(
                    children: [
                      for (var row = 0; row < n; row++)
                        Expanded(
                          child: Row(
                            children: [
                              for (var col = 0; col < n; col++)
                                Expanded(
                                  child: _Cell(
                                    cs: cs,
                                    tree: c.isTree(row * n + col),
                                    mark: c.marks[row * n + col],
                                    conflict: c.hasConflict(row * n + col),
                                    hinted: hinted.contains(row * n + col),
                                    dur: dur,
                                    scheme: scheme,
                                  ),
                                ),
                            ],
                          ),
                        ),
                    ],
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

class _Cell extends StatelessWidget {
  const _Cell({
    required this.cs,
    required this.tree,
    required this.mark,
    required this.conflict,
    required this.hinted,
    required this.dur,
    required this.scheme,
  });

  final double cs;
  final bool tree;
  final TentMark mark;
  final bool conflict;
  final bool hinted;
  final Duration dur;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    var bg = tree
        ? scheme.surfaceContainerLow
        : mark == TentMark.grass
        ? Color.alphaBlend(
            ZenColors.jade.withValues(alpha: 0.08),
            scheme.surfaceContainerLow,
          )
        : scheme.surfaceContainerHigh;
    if (conflict) bg = ZenColors.error.withValues(alpha: 0.28);
    if (hinted) bg = ZenColors.amber.withValues(alpha: 0.35);
    return AnimatedContainer(
      duration: dur,
      curve: Curves.easeOutCubic,
      margin: EdgeInsets.all(cs * 0.04),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(cs * 0.2),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (tree)
            Padding(
              padding: EdgeInsets.all(cs * 0.04),
              child: const CustomPaint(painter: GlyphPainter(Glyph.tree)),
            ),
          if (!tree)
            AnimatedScale(
              scale: mark == TentMark.grass ? 1 : 0,
              duration: dur,
              curve: Curves.easeOutBack,
              child: Padding(
                padding: EdgeInsets.all(cs * 0.2),
                child: const CustomPaint(painter: GlyphPainter(Glyph.grass)),
              ),
            ),
          if (!tree)
            AnimatedScale(
              scale: mark == TentMark.tent ? 1 : 0,
              duration: dur,
              curve: Curves.easeOutBack,
              child: Padding(
                padding: EdgeInsets.all(cs * 0.1),
                child: CustomPaint(
                  painter: GlyphPainter(
                    Glyph.tent,
                    color: conflict ? ZenColors.error : ZenColors.amber,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Nombre de tentes attendu : passe au vert une fois atteint.
class _Count extends StatelessWidget {
  const _Count({
    required this.value,
    required this.done,
    required this.over,
    required this.dur,
  });

  final int value;
  final bool done;
  final bool over;
  final Duration dur;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, box) {
        final s = box.maxWidth;
        return Center(
          child: AnimatedContainer(
            duration: dur,
            curve: Curves.easeOutCubic,
            width: s * 0.72,
            height: s * 0.72,
            decoration: BoxDecoration(
              color: done ? ZenColors.jade : Colors.transparent,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: AnimatedDefaultTextStyle(
              duration: dur,
              style: TextStyle(
                fontSize: s * 0.4,
                fontWeight: FontWeight.w700,
                color: done
                    ? const Color(0xFF04140F)
                    : over
                    ? ZenColors.error
                    : scheme.onSurfaceVariant,
              ),
              child: Text('$value'),
            ),
          ),
        );
      },
    );
  }
}
