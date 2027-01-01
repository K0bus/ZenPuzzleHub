import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/engine/game_session.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/effects_clock.dart';
import '../../../core/widgets/game_scaffold.dart';
import '../../../core/widgets/puzzle_loader.dart';
import '../../../core/widgets/zen_ui.dart';
import '../engine/tents_engine.dart';
import '../state/tents_controller.dart';
import 'tents_effects.dart';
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
  late final TentsController _c = TentsController(widget.puzzle)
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
    // Laisse la vague de victoire se jouer avant la carte de fin.
    winDelay: const Duration(milliseconds: 1100),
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
    board: _Board(c: _c),
  );
}

class _Board extends StatefulWidget {
  const _Board({required this.c});

  final TentsController c;

  @override
  State<_Board> createState() => _BoardState();
}

class _BoardState extends State<_Board> with SingleTickerProviderStateMixin {
  late final EffectsClock _clock = EffectsClock(this)
    ..continuous = () => widget.c.hint != null;
  late final TentsEffects _fx;
  final _labels = _Labels();

  @override
  void initState() {
    super.initState();
    _fx = TentsEffects(_clock, widget.c);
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
    _labels.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final n = c.size;
    final scheme = Theme.of(context).colorScheme;
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, box) {
          final cs = box.maxWidth / (n + 1);
          // La grille commence une case plus bas (nombres de colonnes).
          int? cellAt(Offset p) {
            final col = (p.dx / cs).floor(), row = (p.dy / cs).floor() - 1;
            if (col < 0 || row < 0 || col >= n || row >= n) return null;
            return row * n + col;
          }

          return GestureDetector(
            // Chaque case a sa propre action (semanticsBuilder du peintre).
            excludeFromSemantics: true,
            behavior: HitTestBehavior.opaque,
            // Le glissé part de la case touchée, pas d'après le seuil.
            dragStartBehavior: DragStartBehavior.down,
            onTapUp: (d) {
              final i = cellAt(d.localPosition);
              if (i != null) c.tap(i);
            },
            onPanStart: (d) {
              final i = cellAt(d.localPosition);
              if (i != null) c.dragStart(i);
            },
            onPanUpdate: (d) {
              // On parcourt tout le segment : un geste rapide ne saute
              // aucune case.
              final to = d.localPosition, from = to - d.delta;
              final steps = (d.delta.distance / (cs / 4)).ceil().clamp(1, 200);
              for (var k = 1; k <= steps; k++) {
                final i = cellAt(Offset.lerp(from, to, k / steps)!);
                if (i != null) c.dragOver(i);
              }
            },
            onPanEnd: (_) => c.dragEnd(),
            child: RepaintBoundary(
              // Un nouveau peintre à chaque coup, pour que les libellés
              // d'accessibilité suivent l'état.
              child: ListenableBuilder(
                listenable: c,
                builder: (context, _) => CustomPaint(
                  size: Size.square(box.maxWidth),
                  painter: _TentsPainter(c, scheme, _fx, _labels),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Cache des `TextPainter` des nombres : un par (texte, taille, couleur).
class _Labels {
  final Map<String, TextPainter> _cache = {};

  TextPainter get(String s, double size, Color color) {
    final key = '$s|${(size * 10).round()}|${color.toARGB32()}';
    final hit = _cache[key];
    if (hit != null) return hit;
    if (_cache.length > 200) _clear();
    return _cache[key] = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          color: color,
          fontSize: size,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
  }

  void _clear() {
    for (final tp in _cache.values) {
      tp.dispose();
    }
    _cache.clear();
  }

  void dispose() => _clear();
}

class _TentsPainter extends CustomPainter {
  _TentsPainter(this.c, this.scheme, this.fx, this.labels)
    : super(repaint: Listenable.merge([c, fx.clock]));

  final TentsController c;
  final ColorScheme scheme;
  final TentsEffects fx;
  final _Labels labels;

  final Paint _fill = Paint();
  final Paint _ring = Paint()..style = PaintingStyle.stroke;

  late final Color _treeBg = scheme.surfaceContainerLow;
  late final Color _emptyBg = scheme.surfaceContainerHigh;
  late final Color _grassBg = Color.alphaBlend(
    ZenColors.jade.withValues(alpha: 0.08),
    scheme.surfaceContainerLow,
  );

  /// Échelle (0..1+) du symbole [mark] de la case [i] : pose en rebond,
  /// retrait en fondu de sortie.
  double _pose(int i, TentMark mark, Map<int, double> at) {
    final clock = fx.clock;
    if (c.marks[i] == mark) {
      final p = clock.phase(at[i], TentsEffects.poseSeconds);
      return Curves.easeOutBack.transform(p);
    }
    if (fx.goneMark[i] == mark) {
      final p = clock.phase(fx.goneAt[i], TentsEffects.poseSeconds);
      return 1 - Curves.easeOutCubic.transform(p);
    }
    return 0;
  }

  /// Dessine [glyph] centré dans [box], à l'échelle [scale].
  void _glyph(
    Canvas canvas,
    Rect box,
    Glyph glyph,
    double scale, {
    Color? color,
    double dx = 0,
  }) {
    if (scale <= 0) return;
    canvas.save();
    canvas.translate(box.center.dx + dx, box.center.dy);
    if (scale != 1) canvas.scale(scale);
    canvas.translate(-box.width / 2, -box.height / 2);
    paintGlyph(canvas, box.size, glyph, color: color);
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final clock = fx.clock;
    final n = c.size;
    final cs = size.width / (n + 1);
    final wonAt = fx.wonAt;
    final stagger = TentsEffects.winStagger(n);
    double winOf(int row) {
      if (wonAt == null || !clock.enabled) return 0;
      final local =
          (clock.now - wonAt - row * stagger) / TentsEffects.winPulseSeconds;
      return local <= 0 || local >= 1 ? 0 : math.sin(math.pi * local);
    }

    final hintAlpha = 0.22 + 0.2 * fx.hintPulse;
    for (var i = 0; i < n * n; i++) {
      final r = i ~/ n, col = i % n;
      final cell = Rect.fromLTWH(col * cs, (r + 1) * cs, cs, cs);
      final inner = cell.deflate(cs * 0.04);
      final tree = c.isTree(i);
      final conflict = c.hasConflict(i);
      var bg = _treeBg;
      if (!tree) {
        final grass = math.min(1.0, _pose(i, TentMark.grass, fx.grassAt));
        bg = Color.lerp(_emptyBg, _grassBg, grass)!;
      }
      if (conflict) bg = ZenColors.error.withValues(alpha: 0.28);
      if (fx.hinted.contains(i)) {
        bg = ZenColors.amber.withValues(alpha: hintAlpha);
      }
      final win = winOf(r);
      if (win > 0) {
        bg = Color.alphaBlend(ZenColors.jade.withValues(alpha: 0.3 * win), bg);
      }
      _fill.color = bg;
      canvas.drawRRect(
        RRect.fromRectAndRadius(inner, Radius.circular(cs * 0.2)),
        _fill,
      );
      if (tree) {
        _glyph(canvas, inner.deflate(cs * 0.04), Glyph.tree, 1);
        continue;
      }
      _glyph(
        canvas,
        inner.deflate(cs * 0.2),
        Glyph.grass,
        _pose(i, TentMark.grass, fx.grassAt),
      );
      final shake = clock.phase(fx.shakeAt[i], TentsEffects.shakeSeconds);
      final dx = conflict
          ? math.sin(shake * math.pi * 6) * (1 - shake) * cs * 0.07
          : 0.0;
      _glyph(
        canvas,
        inner.deflate(cs * 0.1),
        Glyph.tent,
        _pose(i, TentMark.tent, fx.tentAt) * (1 + 0.12 * win),
        color: conflict ? ZenColors.error : ZenColors.amber,
        dx: dx,
      );
    }

    for (var col = 0; col < n; col++) {
      _count(
        canvas,
        Offset((col + 0.5) * cs, cs / 2),
        cs,
        c.puzzle.colCounts[col],
        n + col,
        done: c.colDone(col),
        over: c.colOver(col),
      );
    }
    for (var r = 0; r < n; r++) {
      _count(
        canvas,
        Offset((n + 0.5) * cs, (r + 1.5) * cs),
        cs,
        c.puzzle.rowCounts[r],
        r,
        done: c.rowDone(r),
        over: c.rowOver(r),
      );
    }
  }

  /// Nombre de tentes attendu : passe au vert une fois atteint, avec un halo.
  void _count(
    Canvas canvas,
    Offset center,
    double cs,
    int value,
    int key, {
    required bool done,
    required bool over,
  }) {
    final clock = fx.clock;
    final t = clock.phase(fx.countAt[key], TentsEffects.poseSeconds);
    final p = Curves.easeOutCubic.transform(t);
    final k = ((done ? p : 1 - p) * 8).round() / 8;
    if (k > 0) {
      _fill.color = ZenColors.jade.withValues(alpha: k);
      canvas.drawCircle(center, cs * 0.36, _fill);
    }
    final halo = clock.phase(fx.haloAt[key], TentsEffects.haloSeconds);
    if (clock.enabled && halo > 0 && halo < 1) {
      _ring
        ..color = ZenColors.jade.withValues(alpha: 0.6 * (1 - halo))
        ..strokeWidth = cs * 0.05;
      canvas.drawCircle(center, cs * (0.36 + 0.22 * halo), _ring);
    }
    final base = over ? ZenColors.error : scheme.onSurfaceVariant;
    final tp = labels.get(
      '$value',
      cs * 0.4,
      Color.lerp(base, const Color(0xFF04140F), k)!,
    );
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  SemanticsBuilderCallback get semanticsBuilder => (size) {
    final n = c.size;
    final cs = size.width / (n + 1);
    CustomPainterSemantics node(
      int row,
      int col,
      String label, [
      VoidCallback? onTap,
    ]) => CustomPainterSemantics(
      rect: Rect.fromLTWH(col * cs, row * cs, cs, cs),
      properties: SemanticsProperties(
        label: label,
        button: onTap != null,
        textDirection: TextDirection.ltr,
        onTap: onTap,
      ),
    );
    String count(int v) => '$v tente${v > 1 ? 's' : ''}';
    return [
      for (var col = 0; col < n; col++)
        node(0, col, 'colonne ${col + 1} : ${count(c.puzzle.colCounts[col])}'),
      for (var r = 0; r < n; r++) ...[
        for (var col = 0; col < n; col++)
          node(
            r + 1,
            col,
            'ligne ${r + 1}, colonne ${col + 1}, ${_stateLabel(r * n + col)}',
            c.isTree(r * n + col) ? null : () => c.tap(r * n + col),
          ),
        node(r + 1, n, 'ligne ${r + 1} : ${count(c.puzzle.rowCounts[r])}'),
      ],
    ];
  };

  String _stateLabel(int i) {
    if (c.isTree(i)) return 'arbre';
    return switch (c.marks[i]) {
      TentMark.none => 'vide',
      TentMark.tent => c.hasConflict(i) ? 'tente mal placée' : 'tente',
      TentMark.grass => 'herbe',
    };
  }

  @override
  bool shouldRebuildSemantics(_TentsPainter old) => true;

  @override
  bool shouldRepaint(_TentsPainter old) =>
      old.c != c || old.scheme != scheme || old.fx != fx;
}
