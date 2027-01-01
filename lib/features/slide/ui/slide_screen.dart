import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/engine/game_controller.dart';
import '../../../core/engine/game_session.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/effects_clock.dart';
import '../../../core/widgets/game_scaffold.dart';
import '../../../core/widgets/puzzle_loader.dart';
import '../engine/slide_engine.dart';
import '../state/slide_controller.dart';
import 'slide_effects.dart';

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

class _SlideGameState extends State<_SlideGame>
    with SingleTickerProviderStateMixin {
  late final SlideController _c = SlideController(widget.puzzle)
    ..resume(widget.session.saved);
  late final EffectsClock _clock = EffectsClock(this)
    ..continuous = () => _c.hint != null;
  late final SlideEffects _fx;

  @override
  void initState() {
    super.initState();
    _fx = SlideEffects(_clock, _c);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // « Réduire les animations » : tout s'affiche directement.
    _clock.enabled = !MediaQuery.disableAnimationsOf(context);
  }

  @override
  void dispose() {
    _fx.dispose();
    _clock.dispose();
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
      winDelay: SlideEffects.winDelay,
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
      board: _Board(
        c: _c,
        fx: _fx,
        gradient: widget.session.variant == 'colors',
      ),
    );
  }
}

class _Board extends StatefulWidget {
  const _Board({required this.c, required this.fx, required this.gradient});

  final SlideController c;
  final SlideEffects fx;
  final bool gradient;

  @override
  State<_Board> createState() => _BoardState();
}

class _BoardState extends State<_Board> {
  final _numbers = _NumberGlyphs();

  /// Case sous le doigt au début du geste.
  int _down = 0;

  SlideController get c => widget.c;
  SlideEffects get fx => widget.fx;

  @override
  void dispose() {
    _numbers.dispose();
    super.dispose();
  }

  int _cellAt(Offset p, double cs) {
    final n = c.size;
    final col = (p.dx / cs).floor().clamp(0, n - 1);
    final row = (p.dy / cs).floor().clamp(0, n - 1);
    return row * n + col;
  }

  void _play(int cell) {
    if (!c.move(cell) && !c.isOver && c.tiles[cell] != 0) {
      fx.refuse(c.tiles[cell]);
    }
  }

  void _dragStart() {
    if (c.isOver) return;
    c.canSlide(_down) ? fx.startDrag(_down) : _play(_down);
  }

  void _dragEnd(Offset velocity) {
    if (fx.endDrag(velocity)) c.move(_down);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = DefaultTextStyle.of(context).style.copyWith(
      fontWeight: widget.gradient && !MediaQuery.boldTextOf(context)
          ? FontWeight.w500
          : FontWeight.w700,
      color: widget.gradient
          ? ZenColors.ink.withValues(alpha: 0.45)
          : scheme.onSurface,
    );
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, box) {
          final cs = box.maxWidth / c.size;
          _numbers.style = text.copyWith(
            fontSize: cs * (widget.gradient ? 0.24 : 0.4),
          );
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            // Chaque tuile a son propre nœud d'accessibilité.
            excludeFromSemantics: true,
            onTapUp: (d) => _play(_cellAt(d.localPosition, cs)),
            onPanDown: (d) => _down = _cellAt(d.localPosition, cs),
            onPanStart: (_) => _dragStart(),
            onPanUpdate: (d) => fx.updateDrag(d.delta / cs),
            onPanEnd: (d) => _dragEnd(d.velocity.pixelsPerSecond / cs),
            onPanCancel: () => fx.endDrag(Offset.zero),
            child: RepaintBoundary(
              // Le peintre se redessine seul ; on ne le recrée à chaque coup
              // que pour mettre à jour les libellés d'accessibilité.
              child: ListenableBuilder(
                listenable: c,
                builder: (context, _) => CustomPaint(
                  size: Size.square(box.maxWidth),
                  painter: _SlidePainter(
                    c,
                    fx,
                    scheme,
                    _numbers,
                    _play,
                    gradient: widget.gradient,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Cache des `TextPainter` des numéros, vidé quand le style change.
class _NumberGlyphs {
  final Map<int, TextPainter> _cache = {};
  TextStyle _style = const TextStyle();

  set style(TextStyle value) {
    if (value == _style) return;
    _style = value;
    dispose();
  }

  TextPainter get(int number) => _cache[number] ??= TextPainter(
    text: TextSpan(text: '$number', style: _style),
    textDirection: TextDirection.ltr,
  )..layout();

  void dispose() {
    for (final tp in _cache.values) {
      tp.dispose();
    }
    _cache.clear();
  }
}

class _SlidePainter extends CustomPainter {
  _SlidePainter(
    this.c,
    this.fx,
    this.scheme,
    this.numbers,
    this.onTap, {
    required this.gradient,
  }) : super(repaint: Listenable.merge([c, fx.clock, fx.drag]));

  final SlideController c;
  final SlideEffects fx;
  final ColorScheme scheme;
  final _NumberGlyphs numbers;
  final void Function(int cell) onTap;
  final bool gradient;

  final Paint _fill = Paint();
  final Paint _border = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2;

  // Quatre coins doux : la grille résolue forme un dégradé continu.
  static const _corners = [
    Color(0xFFE5B1AE), // haut gauche
    Color(0xFFE8D69C), // haut droite
    Color(0xFFA2D1CF), // bas gauche
    Color(0xFFC2B5DC), // bas droite
  ];

  Color _gradientColor(int number) {
    final n = c.size;
    final goal = number - 1;
    final fx = (goal % n) / (n - 1);
    final fy = (goal ~/ n) / (n - 1);
    final top = Color.lerp(_corners[0], _corners[1], fx)!;
    final bottom = Color.lerp(_corners[2], _corners[3], fx)!;
    return Color.lerp(top, bottom, fy)!;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final n = c.size;
    final cs = size.width / n;
    final won = c.status == GameStatus.won;
    final tile = RRect.fromRectAndRadius(
      Rect.fromCircle(center: Offset.zero, radius: cs * 0.45),
      Radius.circular(cs * 0.2),
    );
    // Fond de la grille : l'emplacement de chaque case.
    _fill.color = scheme.surfaceContainerLowest;
    for (var i = 0; i < n * n; i++) {
      canvas.drawRRect(
        tile.shift(Offset((i % n + 0.5) * cs, (i ~/ n + 0.5) * cs)),
        _fill,
      );
    }
    // À la victoire, la dernière tuile vient combler le vide.
    final filled = won
        ? Curves.easeInOut.transform(
            fx.clock.phase(fx.wonAt, SlideEffects.fillSeconds),
          )
        : 0.0;
    if (filled > 0) {
      final last = Offset(n - 1, n - 1);
      if (filled < 1) {
        canvas.saveLayer(
          last * cs & Size.square(cs),
          Paint()..color = Color.fromRGBO(0, 0, 0, filled),
        );
      }
      _tile(canvas, tile, cs, n * n, n * n - 1, last);
      if (filled < 1) canvas.restore();
    }
    for (var i = 0; i < n * n; i++) {
      final number = c.tiles[i];
      if (number == 0) continue;
      _tile(
        canvas,
        tile,
        cs,
        number,
        i,
        fx.positionOf(number, i) + Offset(fx.shake(number), 0),
      );
    }
  }

  void _tile(
    Canvas canvas,
    RRect shape,
    double cs,
    int number,
    int cell,
    Offset at,
  ) {
    canvas.save();
    canvas.translate((at.dx + 0.5) * cs, (at.dy + 0.5) * cs);
    canvas.scale(1 + 0.06 * fx.wave(cell));
    _fill.color = gradient
        ? _gradientColor(number)
        : scheme.surfaceContainerHigh;
    canvas.drawRRect(shape, _fill);
    Color? border;
    if (fx.hinted.contains(cell)) {
      _fill.color = ZenColors.amber.withValues(alpha: 0.18 * fx.hintPulse);
      canvas.drawRRect(shape, _fill);
      border = ZenColors.amber.withValues(alpha: 0.45 + 0.55 * fx.hintPulse);
    } else if (!gradient && number == cell + 1) {
      border = ZenColors.jade.withValues(
        alpha: fx.clock.phase(fx.placedAt[number], SlideEffects.placedSeconds),
      );
    }
    if (border != null) {
      _border.color = border;
      canvas.drawRRect(shape.deflate(1), _border);
    }
    final tp = numbers.get(number);
    tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
    canvas.restore();
  }

  @override
  SemanticsBuilderCallback get semanticsBuilder => (size) {
    final n = c.size;
    final cs = size.width / n;
    return [
      for (var i = 0; i < n * n; i++)
        CustomPainterSemantics(
          // Le nœud suit la tuile : le lecteur d'écran garde sa sélection.
          key: ValueKey(c.tiles[i]),
          rect: Offset((i % n) * cs, (i ~/ n) * cs) & Size.square(cs),
          properties: SemanticsProperties(
            label:
                '${c.tiles[i] == 0 ? 'case vide' : 'tuile ${c.tiles[i]}'}, '
                'ligne ${i ~/ n + 1}, colonne ${i % n + 1}',
            hint: c.canSlide(i) && !c.isOver ? 'peut glisser' : null,
            button: c.tiles[i] != 0,
            textDirection: TextDirection.ltr,
            onTap: c.tiles[i] == 0 || c.isOver ? null : () => onTap(i),
          ),
        ),
    ];
  };

  // Recréé seulement quand la partie ou le thème change : toujours à jour.
  @override
  bool shouldRepaint(_SlidePainter old) => true;

  @override
  bool shouldRebuildSemantics(_SlidePainter old) => true;
}
