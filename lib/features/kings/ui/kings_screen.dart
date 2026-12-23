import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/engine/game_session.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/game_scaffold.dart';
import '../../../core/widgets/puzzle_loader.dart';
import '../../../core/widgets/zen_ui.dart';
import '../engine/kings_engine.dart';
import '../state/kings_controller.dart';
import 'kings_effects.dart';

class KingsScreen extends StatelessWidget {
  const KingsScreen({super.key, required this.session});

  final GameSession session;

  @override
  Widget build(BuildContext context) => PuzzleLoader<KingsPuzzle>(
    session: session,
    generate: KingsEngine.generate,
    builder: (context, p) => _KingsGame(session: session, puzzle: p),
  );
}

class _KingsGame extends StatefulWidget {
  const _KingsGame({required this.session, required this.puzzle});

  final GameSession session;
  final KingsPuzzle puzzle;

  @override
  State<_KingsGame> createState() => _KingsGameState();
}

class _KingsGameState extends State<_KingsGame> {
  late final KingsController _c = KingsController(widget.puzzle);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GameScaffold(
    session: widget.session,
    controller: _c,
    frame: BoardFrame.none,
    // Laisse la vague de victoire se jouer avant la carte de fin.
    winDelay: const Duration(milliseconds: 1100),
    progress: (_) => ProgressLine(
      label: '${_c.kings.length} / ${_c.size} rois',
      value: _c.kings.length / _c.size,
    ),
    help: 'Touche : repère · double touche : roi · glisse : repères',
    board: ListenableBuilder(
      listenable: _c,
      builder: (context, _) => _Board(c: _c),
    ),
  );
}

class _Board extends StatefulWidget {
  const _Board({required this.c});

  final KingsController c;

  @override
  State<_Board> createState() => _BoardState();
}

class _BoardState extends State<_Board> with SingleTickerProviderStateMixin {
  late final KingsEffects _fx = KingsEffects(c, vsync: this);

  /// Pendant un glisser : vrai si on pose des ronds, faux si on les efface.
  bool _adding = true;
  Offset? _last;

  KingsController get c => widget.c;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // « Réduire les animations » : tout s'affiche directement, sans mouvement.
    _fx.enabled = !MediaQuery.disableAnimationsOf(context);
  }

  @override
  void dispose() {
    _fx.dispose();
    super.dispose();
  }

  int? _cellAt(Offset p, double cs) {
    final col = (p.dx / cs).floor(), r = (p.dy / cs).floor();
    if (col < 0 || r < 0 || col >= c.size || r >= c.size) return null;
    return r * c.size + col;
  }

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 1,
    child: LayoutBuilder(
      builder: (context, box) {
        final side = box.biggest.shortestSide;
        final cs = side / c.size;
        return GestureDetector(
          // Le glisser part de la case touchée, pas d'après le seuil.
          dragStartBehavior: DragStartBehavior.down,
          onTapUp: (d) {
            final i = _cellAt(d.localPosition, cs);
            if (i != null) c.tap(i);
          },
          onLongPressStart: (d) {
            final i = _cellAt(d.localPosition, cs);
            if (i != null) c.longPress(i);
          },
          onPanStart: (d) {
            final i = _cellAt(d.localPosition, cs);
            if (i == null) return;
            _adding = c.marks[i] != KingMark.dot;
            _last = d.localPosition;
            c.paintDot(i, add: _adding);
          },
          onPanUpdate: (d) {
            // On parcourt le segment depuis le dernier point pour ne
            // sauter aucune case quand le doigt va vite.
            final from = _last ?? d.localPosition;
            final to = d.localPosition;
            final steps = ((to - from).distance / (cs / 4)).ceil().clamp(
              1,
              200,
            );
            for (var k = 1; k <= steps; k++) {
              final i = _cellAt(Offset.lerp(from, to, k / steps)!, cs);
              if (i != null) c.paintDot(i, add: _adding);
            }
            _last = to;
          },
          onPanEnd: (_) => _last = null,
          child: CustomPaint(
            size: Size.square(side),
            painter: _KingsPainter(c, _fx, Theme.of(context).colorScheme),
          ),
        );
      },
    ),
  );
}

class _KingsPainter extends CustomPainter {
  _KingsPainter(this.c, this.fx, this.scheme)
    : super(repaint: Listenable.merge([c, fx]));

  final KingsController c;
  final KingsEffects fx;
  final ColorScheme scheme;

  @override
  void paint(Canvas canvas, Size size) {
    final n = c.size;
    final cs = size.width / n;
    final regions = c.puzzle.regions;
    final hinted = c.hint?.cells.toSet() ?? const <int>{};
    final outer = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(12),
    );
    Rect cellRect(int i) =>
        Rect.fromLTWH((i % n) * cs, (i ~/ n) * cs, cs, cs);
    Offset cellCenter(int i) =>
        Offset((i % n + 0.5) * cs, (i ~/ n + 0.5) * cs);

    canvas.save();
    canvas.clipRRect(outer);

    // 1. Couleurs des zones, indice et erreur.
    final errorFade = 1 - fx.phase(fx.errorAt, KingsEffects.errorDuration);
    for (var i = 0; i < n * n; i++) {
      var color = ZenColors.regions[regions[i] % ZenColors.regions.length];
      if (hinted.contains(i)) {
        color = Color.alphaBlend(
          ZenColors.amber.withValues(alpha: 0.35 + 0.3 * fx.hintPulse),
          color,
        );
      }
      if (c.errorCell == i) {
        color = Color.alphaBlend(
          ZenColors.error.withValues(alpha: 0.55 + 0.25 * errorFade),
          color,
        );
      }
      canvas.drawRect(cellRect(i), Paint()..color = color);
    }

    // 2. Cases exclues : éclaircies, pour que les cases encore libres
    // ressortent en couleur.
    for (var i = 0; i < n * n; i++) {
      if (!c.isAutoDot(i)) continue;
      final f = _dotPhase(i);
      if (f <= 0) continue;
      canvas.drawRect(
        cellRect(i),
        Paint()..color = Colors.white.withValues(alpha: 0.22 * f),
      );
    }

    // 3. Halo qui balaie une ligne, une colonne ou une couleur complétée.
    for (final e in fx.doneAt.entries) {
      final cells = fx.groupCells(e.key);
      final step = 0.4 / cells.length;
      for (var j = 0; j < cells.length; j++) {
        final local =
            (fx.now - e.value - j * step) / KingsEffects.haloDuration;
        if (!fx.enabled || local <= 0 || local >= 1) continue;
        canvas.drawRect(
          cellRect(cells[j]),
          Paint()
            ..color = Colors.white.withValues(
              alpha: 0.5 * math.sin(math.pi * local),
            ),
        );
      }
    }

    // 4. Grille et bordures de zones.
    final thin = Paint()
      ..color = ZenColors.ink.withValues(alpha: 0.15)
      ..strokeWidth = 1;
    for (var k = 1; k < n; k++) {
      canvas.drawLine(Offset(k * cs, 0), Offset(k * cs, size.height), thin);
      canvas.drawLine(Offset(0, k * cs), Offset(size.width, k * cs), thin);
    }
    final thick = Paint()
      ..color = ZenColors.ink.withValues(alpha: 0.85)
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < n * n; i++) {
      final r = i ~/ n, col = i % n;
      if (col < n - 1 && regions[i] != regions[i + 1]) {
        canvas.drawLine(
          Offset((col + 1) * cs, r * cs),
          Offset((col + 1) * cs, (r + 1) * cs),
          thick,
        );
      }
      if (r < n - 1 && regions[i] != regions[i + n]) {
        canvas.drawLine(
          Offset(col * cs, (r + 1) * cs),
          Offset((col + 1) * cs, (r + 1) * cs),
          thick,
        );
      }
    }

    // 5. Ondes de pose.
    for (final rp in fx.ripples) {
      final p = (fx.now - rp.start) / KingsEffects.rippleDuration;
      if (!fx.enabled || p <= 0 || p >= 1) continue;
      canvas.drawCircle(
        cellCenter(rp.cell),
        cs * (0.3 + 1.3 * Curves.easeOutCubic.transform(p)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = cs * 0.05
          ..color = ZenColors.ink.withValues(alpha: 0.28 * (1 - p)),
      );
    }

    // 5b. Roi refusé pour conflit : un trait le relie aux rois qui le gênent.
    final bad = c.errorCell;
    if (bad != null) {
      final grow = fx.phase(fx.errorAt, 0.25);
      final from = cellCenter(bad);
      final link = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = cs * 0.07
        ..color = ZenColors.error.withValues(alpha: 0.85);
      for (final k in c.conflicts(bad)) {
        final to = cellCenter(k);
        canvas.drawLine(from, Offset.lerp(from, to, grow)!, link);
        canvas.drawCircle(
          to,
          cs * 0.42,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = cs * 0.05
            ..color = ZenColors.error.withValues(alpha: 0.7 * grow),
        );
      }
    }

    // 6. Ronds : posés à la main ou déduits d'un roi.
    for (var i = 0; i < n * n; i++) {
      if (c.marks[i] == KingMark.king || !c.hasDot(i)) continue;
      final f = _dotPhase(i);
      if (f <= 0) continue;
      final manual = c.marks[i] == KingMark.dot;
      canvas.drawCircle(
        cellCenter(i),
        cs * 0.09 * Curves.easeOutBack.transform(f),
        Paint()
          ..color = ZenColors.ink.withValues(
            alpha: (manual ? 0.7 : 0.4) * f,
          ),
      );
    }

    // 7. Rois : chute avec rebond, ou fondu quand on en retire un.
    for (final e in fx.goneAt.entries) {
      if (c.marks[e.key] == KingMark.king) continue;
      final p = fx.phase(e.value, KingsEffects.goneDuration);
      if (p >= 1) continue;
      _paintCrown(
        canvas,
        cellCenter(e.key),
        cs,
        scale: 1 - 0.35 * p,
        opacity: 1 - p,
      );
    }
    for (var i = 0; i < n * n; i++) {
      if (c.marks[i] != KingMark.king) continue;
      final drop = fx.phase(fx.kingAt[i], KingsEffects.dropDuration);
      final win = fx.wonAt == null
          ? 1.0
          : fx.phase(fx.winStart(i ~/ n), KingsEffects.winPulse);
      _paintCrown(
        canvas,
        cellCenter(i),
        cs,
        scale: 1 + 0.22 * math.sin(math.pi * win),
        dy: -cs * 0.55 * (1 - Curves.bounceOut.transform(drop)),
        opacity: math.min(1, drop * 6),
      );
    }

    // 8. Roi refusé : il tremble et s'efface en rouge sur sa case.
    final errorCell = c.errorCell;
    final ep = fx.phase(fx.errorAt, KingsEffects.errorDuration);
    if (errorCell != null && fx.errorAt != null && fx.enabled && ep < 1) {
      _paintCrown(
        canvas,
        cellCenter(errorCell) +
            Offset(math.sin(ep * math.pi * 6) * cs * 0.09 * (1 - ep), 0),
        cs,
        color: ZenColors.error,
        opacity: 1 - ep,
        backdrop: false,
      );
    }

    canvas.restore();
    canvas.drawRRect(
      outer,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = ZenColors.ink.withValues(alpha: 0.85),
    );
  }

  /// Avancement d'un rond (0 tant qu'il attend son tour dans la cascade).
  double _dotPhase(int i) => fx.phase(fx.dotAt[i], KingsEffects.dotDuration);

  /// Couronne centrée sur [center], dans une case de côté [cs].
  /// Un disque clair en dessous la détache des zones sombres.
  void _paintCrown(
    Canvas canvas,
    Offset center,
    double cs, {
    double dy = 0,
    double scale = 1,
    double opacity = 1,
    Color color = ZenColors.ink,
    bool backdrop = true,
  }) {
    if (opacity <= 0) return;
    final side = cs * 0.6 * scale;
    final r = Rect.fromCenter(
      center: center.translate(0, dy),
      width: side,
      height: side,
    );
    if (backdrop) {
      canvas.drawCircle(
        r.center,
        cs * 0.42 * scale,
        Paint()..color = Colors.white.withValues(alpha: 0.5 * opacity),
      );
    }
    final w = r.width, h = r.height;
    final p = Path()
      ..moveTo(r.left + w * 0.08, r.top + h * 0.8)
      ..lineTo(r.left, r.top + h * 0.25)
      ..lineTo(r.left + w * 0.3, r.top + h * 0.5)
      ..lineTo(r.left + w * 0.5, r.top + h * 0.12)
      ..lineTo(r.left + w * 0.7, r.top + h * 0.5)
      ..lineTo(r.right, r.top + h * 0.25)
      ..lineTo(r.left + w * 0.92, r.top + h * 0.8)
      ..close();
    final base = RRect.fromLTRBR(
      r.left + w * 0.08,
      r.top + h * 0.86,
      r.left + w * 0.92,
      r.bottom,
      Radius.circular(h * 0.05),
    );
    // Contour clair puis aplat : la couronne reste lisible sur toute zone.
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = cs * 0.05
      ..strokeJoin = StrokeJoin.round
      ..color = Colors.white.withValues(alpha: 0.85 * opacity);
    final fill = Paint()..color = color.withValues(alpha: opacity);
    canvas.drawPath(p, outline);
    canvas.drawRRect(base, outline);
    canvas.drawPath(p, fill);
    canvas.drawRRect(base, fill);
  }

  @override
  bool shouldRepaint(_KingsPainter old) =>
      old.c != c || old.fx != fx || old.scheme != scheme;
}
