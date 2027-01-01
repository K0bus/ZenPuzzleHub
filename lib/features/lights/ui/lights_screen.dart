import 'dart:math' as math;

import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/engine/game_session.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/effects_clock.dart';
import '../../../core/widgets/game_scaffold.dart';
import '../../../core/widgets/puzzle_loader.dart';
import '../../../core/widgets/zen_ui.dart';
import '../engine/lights_engine.dart';
import '../state/lights_controller.dart';
import 'lights_effects.dart';

class LightsScreen extends StatelessWidget {
  const LightsScreen({super.key, required this.session});

  final GameSession session;

  @override
  Widget build(BuildContext context) => PuzzleLoader<LightsPuzzle>(
    session: session,
    generate: LightsEngine.generate,
    builder: (context, p) => _LightsGame(session: session, puzzle: p),
  );
}

class _LightsGame extends StatefulWidget {
  const _LightsGame({required this.session, required this.puzzle});

  final GameSession session;
  final LightsPuzzle puzzle;

  @override
  State<_LightsGame> createState() => _LightsGameState();
}

class _LightsGameState extends State<_LightsGame> {
  late final LightsController _c = LightsController(widget.puzzle)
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
    help: 'Touche une case : elle et ses voisines changent',
    winDelay: const Duration(milliseconds: 1100),
    progress: (context) => ProgressLine(
      label: _c.moves > 1 ? '${_c.moves} coups' : '${_c.moves} coup',
      value: _c.litCount / (_c.size * _c.size),
      color: ZenColors.amber,
      trailing: 'objectif ${_c.puzzle.minMoves}',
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

/// Plateau : un seul peintre. Chaque case garde sa luminosité datée
/// ([LightsEffects]) : elle suit l'état réel avec un retard proportionnel à sa
/// distance à la case touchée — une vague de lumière douce.
class _Board extends StatefulWidget {
  const _Board({required this.c});

  final LightsController c;

  @override
  State<_Board> createState() => _BoardState();
}

class _BoardState extends State<_Board> with SingleTickerProviderStateMixin {
  late final EffectsClock _clock = EffectsClock(this)
    ..continuous = () => widget.c.hint != null;
  late final LightsEffects _fx = LightsEffects(_clock, widget.c);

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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final scheme = Theme.of(context).colorScheme;
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, box) {
          final side = box.biggest.shortestSide;
          final cs = side / c.size;
          return Semantics(
            label: 'Plateau de lumières',
            child: GestureDetector(
              // Chaque case a sa propre action (semanticsBuilder du peintre).
              excludeFromSemantics: true,
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) {
                final col = (d.localPosition.dx / cs).floor();
                final r = (d.localPosition.dy / cs).floor();
                if (col < 0 || r < 0 || col >= c.size || r >= c.size) return;
                c.tap(r * c.size + col);
              },
              child: RepaintBoundary(
                // Un nouveau peintre à chaque coup, pour que les libellés
                // d'accessibilité suivent l'état.
                child: ListenableBuilder(
                  listenable: c,
                  builder: (context, _) => CustomPaint(
                    size: Size.square(side),
                    painter: _LightsPainter(c, scheme, _fx),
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

class _LightsPainter extends CustomPainter {
  _LightsPainter(this.c, this.scheme, this.fx)
    : super(repaint: Listenable.merge([c, fx.clock]));

  final LightsController c;
  final ColorScheme scheme;
  final LightsEffects fx;

  final Paint _fill = Paint();
  final Paint _stroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3;

  @override
  void paint(Canvas canvas, Size size) {
    final n = c.size;
    final cs = size.width / n;
    final hinted = c.hint?.cells.toSet() ?? const <int>{};
    final pulse = fx.hintPulse;
    final off = scheme.surfaceContainerHigh;
    final radius = Radius.circular(cs * 0.26);
    for (var i = 0; i < n * n; i++) {
      final r = i ~/ n, col = i % n;
      final g = fx.glow(i);
      final wave = math.sin(fx.winPulse(r) * math.pi);
      final s = (0.92 + 0.08 * g) * (1 + 0.05 * wave);
      final center = Offset((col + 0.5) * cs, (r + 0.5) * cs);
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.scale(s);
      canvas.translate(-center.dx, -center.dy);
      final cell = Rect.fromLTWH(col * cs, r * cs, cs, cs);
      final rect = cell.deflate(cs * 0.05);
      _fill.color = Color.lerp(off, ZenColors.amber, g)!;
      canvas.drawRRect(RRect.fromRectAndRadius(rect, radius), _fill);
      if (hinted.contains(i)) {
        _stroke.color = ZenColors.jade.withValues(alpha: 0.55 + 0.45 * pulse);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            rect.deflate(1.5),
            Radius.circular(cs * 0.26 - 1.5),
          ),
          _stroke,
        );
      }
      canvas.restore();
    }
  }

  @override
  SemanticsBuilderCallback get semanticsBuilder => (size) {
    final n = c.size;
    final cs = size.width / n;
    return [
      for (var i = 0; i < n * n; i++)
        CustomPainterSemantics(
          rect: Rect.fromLTWH(i % n * cs, i ~/ n * cs, cs, cs),
          properties: SemanticsProperties(
            label:
                'ligne ${i ~/ n + 1}, colonne ${i % n + 1}, '
                '${c.lit[i] ? 'allumée' : 'éteinte'}',
            button: true,
            textDirection: TextDirection.ltr,
            onTap: () => c.tap(i),
          ),
        ),
    ];
  };

  @override
  bool shouldRebuildSemantics(_LightsPainter old) => true;

  @override
  bool shouldRepaint(_LightsPainter old) =>
      old.c != c || old.scheme != scheme || old.fx != fx;
}
