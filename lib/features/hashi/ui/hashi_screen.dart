import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/engine/game_session.dart';
import '../../../core/feedback/feedback_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/board_semantics.dart';
import '../../../core/widgets/effects_clock.dart';
import '../../../core/widgets/game_scaffold.dart';
import '../../../core/widgets/number_labels.dart';
import '../../../core/widgets/puzzle_loader.dart';
import '../../../core/widgets/zen_ui.dart';
import '../engine/hashi_engine.dart';
import '../state/hashi_controller.dart';
import 'hashi_effects.dart';

class HashiScreen extends StatelessWidget {
  const HashiScreen({super.key, required this.session});

  final GameSession session;

  @override
  Widget build(BuildContext context) => PuzzleLoader<HashiPuzzle>(
    session: session,
    generate: HashiEngine.generate,
    builder: (context, p) => _HashiGame(session: session, puzzle: p),
  );
}

class _HashiGame extends StatefulWidget {
  const _HashiGame({required this.session, required this.puzzle});

  final GameSession session;
  final HashiPuzzle puzzle;

  @override
  State<_HashiGame> createState() => _HashiGameState();
}

class _HashiGameState extends State<_HashiGame> {
  late final HashiController _c = HashiController(widget.puzzle)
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
    progress: (_) {
      final d = _c.degrees;
      var done = 0;
      for (var i = 0; i < d.length; i++) {
        if (d[i] == widget.puzzle.islands[i].n) done++;
      }
      return ProgressLine(
        label: '$done / ${d.length} îles comblées',
        value: done / d.length,
        color: ZenColors.jade,
      );
    },
    help: 'Touche deux îles voisines, ou glisse de l’une à l’autre',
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

  final HashiController c;

  @override
  State<_Board> createState() => _BoardState();
}

class _BoardState extends State<_Board> with SingleTickerProviderStateMixin {
  late final EffectsClock _clock = EffectsClock(this);
  late final HashiEffects _fx;
  final _labels = NumberLabels();

  int? _selected;
  int? _dragFrom;
  Offset? _dragPos;

  HashiController get c => widget.c;

  @override
  void initState() {
    super.initState();
    // Instantané initial : aucune animation à l'ouverture ni à la reprise.
    _fx = HashiEffects(c);
    _clock.continuous = () => c.hint != null;
    c.addListener(_onChange);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _clock.enabled = !MediaQuery.disableAnimationsOf(context);
  }

  @override
  void dispose() {
    c.removeListener(_onChange);
    _clock.dispose();
    _labels.dispose();
    super.dispose();
  }

  void _onChange() => _fx.sync(c, _clock);

  // --- Gestes -------------------------------------------------------------

  double _cell = 1;

  Offset _centre(int i) {
    final isl = c.puzzle.islands[i];
    return Offset((isl.x + 0.5) * _cell, (isl.y + 0.5) * _cell);
  }

  int? _islandAt(Offset p, {double reach = 0.55}) {
    int? best;
    var bestD = reach * _cell;
    for (var i = 0; i < c.puzzle.islands.length; i++) {
      final d = (_centre(i) - p).distance;
      if (d <= bestD) {
        bestD = d;
        best = i;
      }
    }
    return best;
  }

  /// Arête dont le segment passe près de [p] (appui sur un pont ou un vide).
  int? _edgeAt(Offset p) {
    int? best;
    var bestD = 0.3 * _cell;
    for (var e = 0; e < c.puzzle.edges.length; e++) {
      final ed = c.puzzle.edges[e];
      final a = _centre(ed.a), b = _centre(ed.b);
      final t = ed.horizontal
          ? ((p.dx - a.dx) / (b.dx - a.dx)).clamp(0.0, 1.0)
          : ((p.dy - a.dy) / (b.dy - a.dy)).clamp(0.0, 1.0);
      final q = Offset.lerp(a, b, t)!;
      final d = (q - p).distance;
      if (d < bestD) {
        bestD = d;
        best = e;
      }
    }
    return best;
  }

  void _tap(Offset p) {
    if (c.isOver) return;
    final i = _islandAt(p);
    if (i != null) {
      _tapIsland(i);
      return;
    }
    final e = _edgeAt(p);
    if (e != null) {
      setState(() => _selected = null);
      c.cycle(e);
      return;
    }
    setState(() => _selected = null);
  }

  /// Choisit l'île [i], ou la relie à l'île déjà choisie.
  void _tapIsland(int i) {
    if (c.isOver) return;
    final sel = _selected;
    if (sel == null || sel == i) {
      Haptics.tap();
      setState(() => _selected = sel == i ? null : i);
    } else if (!c.cycleBetween(sel, i)) {
      Haptics.tap();
      setState(() => _selected = i);
    }
  }

  void _panStart(Offset p) {
    if (c.isOver) return;
    _dragFrom = _islandAt(p, reach: 0.7);
    _dragPos = p;
    if (_dragFrom != null) {
      Haptics.tap();
      setState(() => _selected = null);
    }
  }

  void _panUpdate(Offset p, Offset delta) {
    final from = _dragFrom;
    if (from == null) return;
    // On parcourt le segment : un geste rapide ne saute pas l'île visée.
    final steps = (delta.distance / (_cell / 2)).ceil().clamp(1, 100);
    for (var k = 1; k <= steps; k++) {
      final to = _islandAt(p - delta * (1 - k / steps));
      if (to != null && to != from && c.cycleBetween(from, to)) {
        _dragFrom = null;
        _dragPos = null;
        setState(() {});
        return;
      }
    }
    setState(() => _dragPos = p);
  }

  void _panEnd() {
    if (_dragFrom == null) return;
    setState(() {
      _dragFrom = null;
      _dragPos = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final p = c.puzzle;
    return AspectRatio(
      aspectRatio: p.width / p.height,
      child: LayoutBuilder(
        builder: (context, box) {
          _cell = box.maxWidth / p.width;
          return GestureDetector(
            // Chaque île a sa propre action (semanticsBuilder du peintre).
            excludeFromSemantics: true,
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) => _tap(d.localPosition),
            // Le glisser part de l'île touchée, pas d'après le seuil (plus
            // large qu'une case sur les grandes grilles).
            dragStartBehavior: DragStartBehavior.down,
            onPanStart: (d) => _panStart(d.localPosition),
            onPanUpdate: (d) => _panUpdate(d.localPosition, d.delta),
            onPanEnd: (_) => _panEnd(),
            onPanCancel: _panEnd,
            child: RepaintBoundary(
              // Un nouveau peintre à chaque coup, pour que les libellés
              // d'accessibilité suivent l'état.
              child: ListenableBuilder(
                listenable: c,
                builder: (context, _) => CustomPaint(
                  size: Size(box.maxWidth, box.maxWidth * p.height / p.width),
                  painter: _HashiPainter(
                    c: c,
                    clock: _clock,
                    fx: _fx,
                    selected: _selected,
                    dragFrom: _dragFrom,
                    dragPos: _dragPos,
                    scheme: scheme,
                    labels: _labels,
                    onIsland: _tapIsland,
                    repaint: Listenable.merge([c, _clock]),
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

class _HashiPainter extends CustomPainter {
  _HashiPainter({
    required Listenable repaint,
    required this.c,
    required this.clock,
    required this.fx,
    required this.selected,
    required this.dragFrom,
    required this.dragPos,
    required this.scheme,
    required this.labels,
    required this.onIsland,
  }) : _spoken = [...c.counts, selected, c.hint],
       super(repaint: repaint);

  final HashiController c;
  final EffectsClock clock;
  final HashiEffects fx;
  final int? selected;
  final int? dragFrom;
  final Offset? dragPos;
  final ColorScheme scheme;
  final NumberLabels labels;

  /// Appui sur une île, le même que celui du doigt.
  final ValueChanged<int> onIsland;

  /// État lu par le lecteur d'écran : les libellés ne sont refaits que s'il
  /// change, jamais pendant une animation.
  final List<Object?> _spoken;

  @override
  void paint(Canvas canvas, Size size) {
    final p = c.puzzle;
    final cs = size.width / p.width;
    Offset centre(int i) =>
        Offset((p.islands[i].x + 0.5) * cs, (p.islands[i].y + 0.5) * cs);
    final r = cs * 0.38;
    final lineW = math.max(2.0, cs * 0.07);
    final degrees = c.degrees;
    final win = fx.win(c, clock);
    final flash = fx.flash(clock);
    final hinted = c.hint?.cells.toSet() ?? const <int>{};
    final hintAlpha = 0.35 + 0.15 * fx.breath(clock);

    // Pastilles discrètes aux nœuds de la grille.
    final dot = Paint()..color = scheme.outlineVariant.withValues(alpha: 0.6);
    for (var y = 0; y < p.height; y++) {
      for (var x = 0; x < p.width; x++) {
        canvas.drawCircle(
          Offset((x + 0.5) * cs, (y + 0.5) * cs),
          cs * 0.03,
          dot,
        );
      }
    }

    // Voisines possibles de l'île choisie.
    final sel = selected ?? dragFrom;
    if (sel != null) {
      for (final o in c.neighbours(sel)) {
        canvas.drawCircle(
          centre(o),
          r + cs * 0.08,
          Paint()
            ..color = ZenColors.amber.withValues(alpha: 0.35)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
    }

    // Ponts.
    for (var e = 0; e < p.edges.length; e++) {
      final s = fx.bridges[e].value(clock);
      if (s <= 0.001) continue;
      final ed = p.edges[e];
      final a = centre(ed.a), b = centre(ed.b);
      final dir = (b - a) / (b - a).distance;
      final nrm = Offset(-dir.dy, dir.dx);
      final okBoth =
          degrees[ed.a] == p.islands[ed.a].n &&
          degrees[ed.b] == p.islands[ed.b].n;
      final over =
          degrees[ed.a] > p.islands[ed.a].n ||
          degrees[ed.b] > p.islands[ed.b].n;
      final color = win > 0
          ? Color.lerp(scheme.onSurfaceVariant, ZenColors.jade, win)!
          : over
          ? ZenColors.error.withValues(alpha: 0.75)
          : okBoth
          ? ZenColors.jade
          : scheme.onSurfaceVariant;
      final paint = Paint()
        ..color = color
        ..strokeWidth = lineW
        ..strokeCap = StrokeCap.round;
      final d = cs * 0.085 * (s - 1).clamp(0.0, 1.0);
      final first = s.clamp(0.0, 1.0);
      final second = (s - 1).clamp(0.0, 1.0);
      canvas.drawLine(a - nrm * d, a + (b - a) * first - nrm * d, paint);
      if (second > 0) {
        canvas.drawLine(a + nrm * d, a + (b - a) * second + nrm * d, paint);
      }
    }

    // Refus : un trait rouge qui s'efface.
    final refused = fx.flashEdge;
    if (flash > 0 && refused != null) {
      final ed = p.edges[refused];
      canvas.drawLine(
        centre(ed.a),
        centre(ed.b),
        Paint()
          ..color = ZenColors.error.withValues(alpha: 0.6 * flash)
          ..strokeWidth = lineW
          ..strokeCap = StrokeCap.round,
      );
    }

    // Trait de glissement.
    if (dragFrom != null && dragPos != null) {
      canvas.drawLine(
        centre(dragFrom!),
        dragPos!,
        Paint()
          ..color = ZenColors.amber.withValues(alpha: 0.6)
          ..strokeWidth = lineW
          ..strokeCap = StrokeCap.round,
      );
    }

    // Îles.
    for (var i = 0; i < p.islands.length; i++) {
      final isl = p.islands[i];
      final o = centre(i);
      final g = fx.glows[i].value(clock);
      final excess = degrees[i] > isl.n;
      // Petite vague à la victoire, du coin haut-gauche vers le bas-droit.
      final phase = (win * 1.6 - (isl.x + isl.y) / (p.width + p.height)).clamp(
        0.0,
        1.0,
      );
      final pulse = win > 0 && win < 1
          ? 1 + 0.14 * math.sin(phase * math.pi)
          : 1.0;
      final radius = r * pulse;
      final base = hinted.contains(i)
          ? Color.alphaBlend(
              ZenColors.amber.withValues(alpha: hintAlpha),
              scheme.surfaceContainerHigh,
            )
          : scheme.surfaceContainerHigh;
      canvas.drawCircle(
        o,
        radius,
        Paint()..color = Color.lerp(base, ZenColors.jade, g)!,
      );
      final ring = i == selected || i == dragFrom
          ? ZenColors.amber
          : excess
          ? ZenColors.error
          : Color.lerp(scheme.outline, ZenColors.jade, g)!;
      canvas.drawCircle(
        o,
        radius,
        Paint()
          ..color = ring
          ..style = PaintingStyle.stroke
          ..strokeWidth = i == selected || i == dragFrom ? 3 : 2,
      );
      final tp = labels.get(
        '${isl.n}',
        cs * 0.42,
        Color.lerp(
          excess ? ZenColors.error : scheme.onSurface,
          const Color(0xFF04140F),
          g,
        )!,
      );
      tp.paint(canvas, o - Offset(tp.width / 2, tp.height / 2));
    }
  }

  @override
  SemanticsBuilderCallback get semanticsBuilder => (size) {
    final p = c.puzzle;
    final cs = size.width / p.width;
    final degrees = c.degrees;
    final hinted = c.hint?.cells ?? const <int>[];
    return [
      for (final (i, isl) in p.islands.indexed)
        boardNode(
          Rect.fromLTWH(isl.x * cs, isl.y * cs, cs, cs),
          cellLabel(isl.y * p.width + isl.x, p.width, [
            'île de ${isl.n}',
            if (degrees[i] == isl.n) 'comblée',
            if (degrees[i] > isl.n) 'trop de ponts',
            for (final e in p.incident[i]) _bridgeLabel(i, e),
            if (hinted.contains(i)) 'indice',
          ]),
          selected: selected == i,
          onTap: () => onIsland(i),
        ),
    ];
  };

  /// Voisine de l'île [i] par l'arête [e] : « à droite 1 pont ».
  String _bridgeLabel(int i, int e) {
    final ed = c.puzzle.edges[e];
    final from = c.puzzle.islands[i];
    final to = c.puzzle.islands[ed.a == i ? ed.b : ed.a];
    final where = ed.horizontal
        ? (to.x > from.x ? 'à droite' : 'à gauche')
        : (to.y > from.y ? 'en bas' : 'en haut');
    return switch (c.counts[e]) {
      0 => '$where aucun pont',
      1 => '$where 1 pont',
      final n => '$where $n ponts',
    };
  }

  @override
  bool shouldRebuildSemantics(_HashiPainter old) =>
      old.c != c || !listEquals(old._spoken, _spoken);

  @override
  bool shouldRepaint(_HashiPainter old) =>
      old.selected != selected ||
      old.dragFrom != dragFrom ||
      old.dragPos != dragPos ||
      old.scheme != scheme;
}
