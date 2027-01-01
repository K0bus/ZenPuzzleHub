import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/engine/game_session.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/board_semantics.dart';
import '../../../core/widgets/game_scaffold.dart';
import '../../../core/widgets/puzzle_loader.dart';
import '../engine/numbersum_engine.dart';
import '../state/numbersum_controller.dart';

class NumberSumScreen extends StatelessWidget {
  const NumberSumScreen({super.key, required this.session});

  final GameSession session;

  @override
  Widget build(BuildContext context) => PuzzleLoader<NumberSumPuzzle>(
    session: session,
    generate: NumberSumEngine.generate,
    builder: (context, p) => _NumberSumGame(session: session, puzzle: p),
  );
}

class _NumberSumGame extends StatefulWidget {
  const _NumberSumGame({required this.session, required this.puzzle});

  final GameSession session;
  final NumberSumPuzzle puzzle;

  @override
  State<_NumberSumGame> createState() => _NumberSumGameState();
}

class _NumberSumGameState extends State<_NumberSumGame> {
  late final NumberSumController _c = NumberSumController(widget.puzzle)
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
    winDelay: const Duration(milliseconds: 1100),
    help: 'Touche pour retirer · appui long pour garder',
    board: ListenableBuilder(
      listenable: _c,
      builder: (context, _) => _Board(c: _c),
    ),
  );
}

class _Board extends StatelessWidget {
  const _Board({required this.c});

  final NumberSumController c;

  @override
  Widget build(BuildContext context) {
    final n = c.size;
    final scheme = Theme.of(context).colorScheme;
    final hinted = c.hint?.cells.toSet() ?? const <int>{};
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, box) {
          final cs = box.maxWidth / (n + 1);
          return Column(
            children: [
              for (var r = 0; r < n; r++)
                SizedBox(
                  height: cs,
                  child: Row(
                    children: [
                      for (var col = 0; col < n; col++)
                        _cell(context, r * n + col, cs, hinted, scheme),
                      _Target(
                        name: 'ligne ${r + 1}',
                        size: cs,
                        target: c.puzzle.rowTargets[r],
                        current: c.lineSum(c.rowCells(r)),
                        locked: c.isLineLocked(c.rowLine(r)),
                        onTap: () => c.toggleLock(c.rowLine(r)),
                      ),
                    ],
                  ),
                ),
              SizedBox(
                height: cs,
                child: Row(
                  children: [
                    for (var col = 0; col < n; col++)
                      _Target(
                        name: 'colonne ${col + 1}',
                        size: cs,
                        target: c.puzzle.colTargets[col],
                        current: c.lineSum(c.colCells(col)),
                        locked: c.isLineLocked(c.colLine(col)),
                        onTap: () => c.toggleLock(c.colLine(col)),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _cell(
    BuildContext context,
    int i,
    double cs,
    Set<int> hinted,
    ColorScheme scheme,
  ) {
    final mark = c.marks[i];
    final removed = mark == CellMark.removed;
    final reduce = MediaQuery.disableAnimationsOf(context);
    Duration ms(int v) => reduce ? Duration.zero : Duration(milliseconds: v);
    final locked = c.isCellLocked(i);
    var bg = scheme.surfaceContainerHigh;
    if (hinted.contains(i)) bg = ZenColors.amber.withValues(alpha: 0.35);
    if (c.errorCell == i) bg = ZenColors.error.withValues(alpha: 0.35);
    void press() => c.tap(i);
    void longPress() => c.tap(i, longPress: true);
    final semantics = cellLabel(i, c.size, [
      '${c.puzzle.values[i]}',
      switch (mark) {
        CellMark.none => 'libre',
        CellMark.kept => 'gardée',
        CellMark.removed => 'retirée',
      },
      if (locked) 'verrouillée',
      if (c.errorCell == i) 'refusée',
      if (hinted.contains(i)) 'indice',
    ]);
    return Semantics(
      container: true,
      button: true,
      label: semantics,
      onTap: press,
      onLongPress: longPress,
      onLongPressHint: c.eraseMode ? 'garder' : 'retirer',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: press,
        onLongPress: longPress,
        child: AnimatedScale(
          // Une case retirée se tasse doucement ; une case gardée « respire ».
          scale: removed ? 0.78 : (mark == CellMark.kept ? 1.0 : 0.96),
          duration: ms(320),
          curve: removed ? Curves.easeInCubic : Curves.easeOutBack,
          child: AnimatedContainer(
            duration: ms(320),
            curve: Curves.easeOutCubic,
            width: cs - cs * 0.12,
            height: cs - cs * 0.12,
            margin: EdgeInsets.all(cs * 0.06),
            decoration: BoxDecoration(
              color: removed
                  ? Colors.transparent
                  : locked && mark != CellMark.kept
                  ? Color.alphaBlend(ZenColors.jade.withValues(alpha: 0.10), bg)
                  : bg,
              borderRadius: BorderRadius.circular(cs * (removed ? 0.5 : 0.28)),
              border: Border.all(
                color: mark == CellMark.kept
                    ? ZenColors.jade
                    : removed
                    ? scheme.outlineVariant
                    : Colors.transparent,
                width: 2,
              ),
            ),
            child: Center(
              child: AnimatedOpacity(
                duration: ms(320),
                opacity: removed ? 0.2 : (locked ? 0.75 : 1),
                child: AnimatedDefaultTextStyle(
                  duration: ms(220),
                  style: TextStyle(
                    fontSize: cs * (removed ? 0.3 : 0.4),
                    fontWeight: mark == CellMark.kept
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: scheme.onSurface,
                  ),
                  child: Text('${c.puzzle.values[i]}'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Somme visée : l'anneau se referme à mesure qu'on retire le superflu.
/// Affiche aussi la somme réelle courante ; un appui verrouille la ligne
/// quand la cible est atteinte (et la déverrouille ensuite).
class _Target extends StatelessWidget {
  const _Target({
    required this.name,
    required this.size,
    required this.target,
    required this.current,
    required this.locked,
    required this.onTap,
  });

  /// « ligne 2 » ou « colonne 3 », pour le lecteur d'écran.
  final String name;
  final double size;
  final int target;
  final int current;
  final bool locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final dur = reduce ? Duration.zero : const Duration(milliseconds: 350);
    final done = current == target;
    final ratio = current == 0 ? 1.0 : (target / current).clamp(0.0, 1.0);
    final onJade = const Color(0xFF04140F);
    final sumColor = done
        ? onJade.withValues(alpha: 0.75)
        : current < target
        ? ZenColors.error
        : scheme.onSurfaceVariant;
    return Semantics(
      container: true,
      button: true,
      label:
          '$name, somme à atteindre $target, somme actuelle $current'
          '${locked ? ', verrouillée' : ''}',
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Padding(
            padding: EdgeInsets.all(size * 0.1),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: ratio),
              duration: dur,
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => CustomPaint(
                painter: _RingPainter(
                  ratio: v,
                  done: done,
                  locked: locked,
                  track: scheme.surfaceContainerHighest,
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$target',
                        style: TextStyle(
                          fontSize: size * 0.3,
                          height: 1.05,
                          fontWeight: FontWeight.w700,
                          color: done ? onJade : scheme.onSurface,
                        ),
                      ),
                      // Somme réelle, qui défile d'une valeur à l'autre.
                      TweenAnimationBuilder<double>(
                        tween: Tween(end: current.toDouble()),
                        duration: dur,
                        curve: Curves.easeOutCubic,
                        builder: (context, value, _) => locked
                            ? Icon(
                                Icons.lock_rounded,
                                size: size * 0.2,
                                color: onJade,
                              )
                            : Text(
                                '${value.round()}',
                                style: TextStyle(
                                  fontSize: size * 0.2,
                                  height: 1.05,
                                  color: sumColor,
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.ratio,
    required this.done,
    required this.locked,
    required this.track,
  });

  final double ratio;
  final bool done;
  final bool locked;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final c = size.center(Offset.zero);
    final w = r * 0.14;
    if (done) {
      canvas.drawCircle(c, r, Paint()..color = ZenColors.jade);
      if (locked) {
        canvas.drawCircle(
          c,
          r - w / 2,
          Paint()
            ..color = const Color(0xFF04140F).withValues(alpha: 0.55)
            ..style = PaintingStyle.stroke
            ..strokeWidth = w * 0.6,
        );
      }
      return;
    }
    canvas.drawCircle(
      c,
      r - w / 2,
      Paint()
        ..color = track
        ..style = PaintingStyle.stroke
        ..strokeWidth = w,
    );
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r - w / 2),
      -math.pi / 2,
      2 * math.pi * ratio,
      false,
      Paint()
        ..color = ZenColors.amber
        ..style = PaintingStyle.stroke
        ..strokeWidth = w
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.ratio != ratio ||
      old.done != done ||
      old.locked != locked ||
      old.track != track;
}
