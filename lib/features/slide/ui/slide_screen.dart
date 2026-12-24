import 'package:material_ui/material_ui.dart';

import '../../../core/engine/game_controller.dart';
import '../../../core/engine/game_session.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/game_scaffold.dart';
import '../../../core/widgets/puzzle_loader.dart';
import '../engine/slide_engine.dart';
import '../state/slide_controller.dart';

class SlideScreen extends StatelessWidget {
  const SlideScreen({super.key, required this.session});

  final GameSession session;

  @override
  Widget build(BuildContext context) => PuzzleLoader<SlidePuzzle>(
    session: session,
    generate: SlideEngine.generate,
    synchronous: true,
    builder: (context, p) => _SlideGame(session: session, puzzle: p),
  );
}

class _SlideGame extends StatefulWidget {
  const _SlideGame({required this.session, required this.puzzle});

  final GameSession session;
  final SlidePuzzle puzzle;

  @override
  State<_SlideGame> createState() => _SlideGameState();
}

class _SlideGameState extends State<_SlideGame> {
  late final SlideController _c = SlideController(widget.puzzle);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GameScaffold(
      session: widget.session,
      controller: _c,
      help: 'Touche ou glisse une tuile vers la case vide',
      winDelay: const Duration(milliseconds: 1100),
      progress: (context) => Align(
        alignment: Alignment.centerLeft,
        child: Text(
          'Coups : ${_c.moves}',
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
            color: scheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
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
        builder: (context, _) =>
            _Board(c: _c, gradient: widget.session.variant == 'colors'),
      ),
    );
  }
}

class _Board extends StatefulWidget {
  const _Board({required this.c, required this.gradient});

  final SlideController c;
  final bool gradient;

  @override
  State<_Board> createState() => _BoardState();
}

class _BoardState extends State<_Board> {
  // Glisser au doigt : tuiles entraînées, direction (vers le vide) et recul.
  Set<int> _dragged = const {};
  Offset _dir = Offset.zero;
  double _offset = 0;
  bool _dragging = false;
  int _tapped = -1;

  SlideController get c => widget.c;

  int _cellAt(Offset p, double cs) {
    final n = c.size;
    final col = (p.dx / cs).floor().clamp(0, n - 1);
    final row = (p.dy / cs).floor().clamp(0, n - 1);
    return row * n + col;
  }

  void _dragStart(DragStartDetails d, double cs) {
    final i = _cellAt(d.localPosition, cs);
    _dragging = false;
    if (!c.canSlide(i) || c.isOver) return;
    final n = c.size;
    final b = c.blank;
    final step = i ~/ n == b ~/ n ? (i > b ? 1 : -1) : (i > b ? n : -n);
    // Toutes les tuiles entre le vide (exclu) et la tuile touchée (incluse).
    final moved = <int>{};
    for (var at = b + step; ; at += step) {
      moved.add(at);
      if (at == i) break;
    }
    final horizontal = step.abs() == 1;
    _dragged = moved;
    // Les tuiles se déplacent vers le vide : direction opposée au pas.
    _dir = horizontal
        ? Offset(-step.toDouble(), 0)
        : Offset(0, step > 0 ? -1 : 1);
    _tapped = i;
    _dragging = true;
    _offset = 0;
    setState(() {});
  }

  void _dragUpdate(DragUpdateDetails d, double cs) {
    if (!_dragging) return;
    final along = d.delta.dx * _dir.dx + d.delta.dy * _dir.dy;
    setState(() => _offset = (_offset + along).clamp(0.0, cs));
  }

  void _dragEnd(double cs) {
    if (!_dragging) return;
    final commit = _offset > cs * 0.35;
    _dragging = false;
    _dragged = const {};
    _offset = 0;
    setState(() {});
    if (commit) c.move(_tapped);
  }

  @override
  Widget build(BuildContext context) {
    final n = c.size;
    final scheme = Theme.of(context).colorScheme;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final hinted = c.hint?.cells.toSet() ?? const <int>{};
    final won = c.status == GameStatus.won;
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, box) {
          final cs = box.maxWidth / n;
          final slide = reduced
              ? Duration.zero
              : const Duration(milliseconds: 220);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) => c.move(_cellAt(d.localPosition, cs)),
            onPanStart: (d) => _dragStart(d, cs),
            onPanUpdate: (d) => _dragUpdate(d, cs),
            onPanEnd: (_) => _dragEnd(cs),
            onPanCancel: () => _dragEnd(cs),
            child: Stack(
              children: [
                // Fond de la grille : l'emplacement de chaque case.
                for (var i = 0; i < n * n; i++)
                  Positioned(
                    left: (i % n) * cs,
                    top: (i ~/ n) * cs,
                    width: cs,
                    height: cs,
                    child: Padding(
                      padding: EdgeInsets.all(cs * 0.05),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerLowest,
                          borderRadius: BorderRadius.circular(cs * 0.2),
                        ),
                      ),
                    ),
                  ),
                // À la victoire, la dernière tuile vient combler le vide.
                Positioned(
                  left: (n - 1) * cs,
                  top: (n - 1) * cs,
                  width: cs,
                  height: cs,
                  child: IgnorePointer(
                    child: AnimatedOpacity(
                      opacity: won ? 1 : 0,
                      duration: reduced
                          ? Duration.zero
                          : const Duration(milliseconds: 700),
                      curve: Curves.easeInOut,
                      child: _Tile(
                        number: n * n,
                        n: n,
                        cs: cs,
                        gradient: widget.gradient,
                        placed: true,
                        hinted: false,
                        won: true,
                      ),
                    ),
                  ),
                ),
                for (var i = 0; i < n * n; i++)
                  if (c.tiles[i] != 0)
                    AnimatedPositioned(
                      key: ValueKey(c.tiles[i]),
                      duration: _dragging ? Duration.zero : slide,
                      curve: Curves.easeOutCubic,
                      left:
                          (i % n) * cs +
                          (_dragged.contains(i) ? _dir.dx * _offset : 0),
                      top:
                          (i ~/ n) * cs +
                          (_dragged.contains(i) ? _dir.dy * _offset : 0),
                      width: cs,
                      height: cs,
                      child: _Tile(
                        number: c.tiles[i],
                        n: n,
                        cs: cs,
                        gradient: widget.gradient,
                        placed: c.tiles[i] == i + 1,
                        hinted: hinted.contains(i),
                        won: won,
                      ),
                    ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.number,
    required this.n,
    required this.cs,
    required this.gradient,
    required this.placed,
    required this.hinted,
    required this.won,
  });

  final int number;
  final int n;
  final double cs;
  final bool gradient;
  final bool placed;
  final bool hinted;
  final bool won;

  // Quatre coins doux : la grille résolue forme un dégradé continu.
  static const _corners = [
    Color(0xFFE5B1AE), // haut gauche
    Color(0xFFE8D69C), // haut droite
    Color(0xFFA2D1CF), // bas gauche
    Color(0xFFC2B5DC), // bas droite
  ];

  Color _gradientColor() {
    final goal = number - 1;
    final fx = n == 1 ? 0.0 : (goal % n) / (n - 1);
    final fy = n == 1 ? 0.0 : (goal ~/ n) / (n - 1);
    final top = Color.lerp(_corners[0], _corners[1], fx)!;
    final bottom = Color.lerp(_corners[2], _corners[3], fx)!;
    return Color.lerp(top, bottom, fy)!;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final Color bg = gradient ? _gradientColor() : scheme.surfaceContainerHigh;
    final Color fg = gradient ? ZenColors.ink : scheme.onSurface;
    final highlight = hinted
        ? ZenColors.amber
        : (placed && !gradient ? ZenColors.jade : Colors.transparent);
    return Padding(
      padding: EdgeInsets.all(cs * 0.05),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(cs * 0.2),
          border: Border.all(
            color: won && !gradient ? ZenColors.jade : highlight,
            width: 2,
          ),
        ),
        child: Center(
          child: Text(
            '$number',
            style: TextStyle(
              fontSize: cs * (gradient ? 0.24 : 0.4),
              fontWeight: gradient ? FontWeight.w500 : FontWeight.w700,
              color: gradient ? fg.withValues(alpha: 0.45) : fg,
            ),
          ),
        ),
      ),
    );
  }
}
