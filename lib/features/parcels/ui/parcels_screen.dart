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
import '../engine/parcels_engine.dart';
import '../state/parcels_controller.dart';
import 'parcels_effects.dart';

class ParcelsScreen extends StatelessWidget {
  const ParcelsScreen({super.key, required this.session});

  final GameSession session;

  @override
  Widget build(BuildContext context) => PuzzleLoader<ParcelsPuzzle>(
    session: session,
    generate: ParcelsEngine.generate,
    // Quelques millisecondes, même en Maître.
    synchronous: true,
    builder: (context, p) => _ParcelsGame(session: session, puzzle: p),
  );
}

class _ParcelsGame extends StatefulWidget {
  const _ParcelsGame({required this.session, required this.puzzle});

  final GameSession session;
  final ParcelsPuzzle puzzle;

  @override
  State<_ParcelsGame> createState() => _ParcelsGameState();
}

class _ParcelsGameState extends State<_ParcelsGame> {
  late final ParcelsController _c = ParcelsController(widget.puzzle)
    ..resume(widget.session.saved);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.puzzle.solution.length;
    return GameScaffold(
      session: widget.session,
      controller: _c,
      // Laisse la vague de victoire se jouer avant la carte de fin.
      winDelay: const Duration(milliseconds: 1100),
      help: 'Glisse d’un coin à l’autre · touche une parcelle pour l’enlever',
      progress: (_) => ProgressLine(
        label: 'Parcelles',
        value: _c.fitting / total,
        trailing: '${_c.fitting} / $total',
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
}

class _Board extends StatefulWidget {
  const _Board({required this.c});

  final ParcelsController c;

  @override
  State<_Board> createState() => _BoardState();
}

class _BoardState extends State<_Board> with SingleTickerProviderStateMixin {
  late final EffectsClock _clock = EffectsClock(this)
    ..continuous = () => widget.c.hint != null;
  late final ParcelsEffects _fx;
  final _labels = _Labels();

  @override
  void initState() {
    super.initState();
    _fx = ParcelsEffects(_clock, widget.c);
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
          final cs = box.maxWidth / n;
          // Un doigt qui sort du plateau reste sur la case du bord.
          int cellAt(Offset p) {
            final col = (p.dx / cs).floor().clamp(0, n - 1);
            final row = (p.dy / cs).floor().clamp(0, n - 1);
            return row * n + col;
          }

          return RawGestureDetector(
            // Chaque case a sa propre action (semanticsBuilder du peintre).
            excludeFromSemantics: true,
            behavior: HitTestBehavior.opaque,
            gestures: {
              TapGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                    TapGestureRecognizer.new,
                    (g) => g
                      ..gestureSettings = MediaQuery.maybeGestureSettingsOf(
                        context,
                      )
                      ..onTapUp = (d) => c.tap(cellAt(d.localPosition)),
                  ),
              _OneFingerPan:
                  GestureRecognizerFactoryWithHandlers<_OneFingerPan>(
                    _OneFingerPan.new,
                    (g) => g
                      ..gestureSettings = MediaQuery.maybeGestureSettingsOf(
                        context,
                      )
                      // Le tracé part de la case touchée, pas d'après le seuil.
                      ..dragStartBehavior = DragStartBehavior.down
                      ..onStart = ((d) => c.dragStart(cellAt(d.localPosition)))
                      ..onUpdate = ((d) => c.dragOver(cellAt(d.localPosition)))
                      ..onEnd = ((_) => c.dragEnd())
                      ..onCancel = c.dragCancel,
                  ),
            },
            child: RepaintBoundary(
              // Un nouveau peintre à chaque coup, pour que les libellés
              // d'accessibilité suivent l'état.
              child: ListenableBuilder(
                listenable: c,
                builder: (context, _) => CustomPaint(
                  size: Size.square(box.maxWidth),
                  painter: _ParcelsPainter(c, scheme, _fx, _labels),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Glissé à un seul doigt : un second doigt posé pendant le tracé est ignoré.
class _OneFingerPan extends PanGestureRecognizer {
  bool _busy = false;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    if (_busy) return;
    _busy = true;
    super.addAllowedPointer(event);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    _busy = false;
    super.didStopTrackingLastPointer(pointer);
  }
}

/// Cache des `TextPainter` des nombres : un par (texte, taille, couleur).
class _Labels {
  final Map<String, TextPainter> _cache = {};

  TextPainter get(String s, double size, Color color) {
    final key = '$s|${(size * 10).round()}|${color.toARGB32()}';
    final hit = _cache[key];
    if (hit != null) return hit;
    if (_cache.length > 200) dispose();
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

  void dispose() {
    for (final tp in _cache.values) {
      tp.dispose();
    }
    _cache.clear();
  }
}

class _ParcelsPainter extends CustomPainter {
  _ParcelsPainter(this.c, this.scheme, this.fx, this.labels)
    : super(repaint: Listenable.merge([c, fx.clock]));

  final ParcelsController c;
  final ColorScheme scheme;
  final ParcelsEffects fx;
  final _Labels labels;

  final Paint _fill = Paint();
  final Paint _line = Paint()..style = PaintingStyle.stroke;

  /// Parcelle dont la surface ne correspond pas (encore) à un nombre.
  late final Color _neutral = Color.alphaBlend(
    scheme.onSurface.withValues(alpha: 0.12),
    scheme.surfaceContainerHigh,
  );

  Rect _rect(Parcel p, double cs) => Rect.fromLTWH(
    p.left * cs,
    p.top * cs,
    p.width * cs,
    p.height * cs,
  ).deflate(cs * 0.04);

  RRect _round(Rect r, double cs) =>
      RRect.fromRectAndRadius(r, Radius.circular(cs * 0.2));

  @override
  void paint(Canvas canvas, Size size) {
    final clock = fx.clock;
    final n = c.size;
    final cs = size.width / n;

    _fill.color = scheme.surfaceContainerHigh;
    for (var i = 0; i < n * n; i++) {
      final cell = Rect.fromLTWH(i % n * cs, i ~/ n * cs, cs, cs);
      canvas.drawRRect(_round(cell.deflate(cs * 0.04), cs), _fill);
    }

    for (final l in fx.leaving) {
      final t = clock.phase(l.start, ParcelsEffects.goneSeconds);
      if (t < 1) _plot(canvas, cs, l.parcel, l.tint, 1 - t, 1 - 0.05 * t);
    }
    final draft = c.draft;
    for (final p in c.placed) {
      final t = Curves.easeOutBack.transform(
        clock.phase(fx.poseAt[p], ParcelsEffects.poseSeconds),
      );
      final win = fx.winPulse(p);
      // Une parcelle que le tracé va remplacer s'efface à moitié.
      final replaced = draft != null && draft.area > 1 && draft.overlaps(p);
      _plot(
        canvas,
        cs,
        p,
        fx.tints[p] ?? 0,
        replaced ? 0.4 : 1,
        0.9 + 0.1 * t + 0.04 * win,
        glow: win,
      );
    }

    final hinted = fx.hinted;
    if (hinted != null) {
      final pulse = fx.hintPulse;
      final box = _round(_rect(hinted, cs), cs);
      _fill.color = ZenColors.amber.withValues(alpha: 0.16 + 0.16 * pulse);
      canvas.drawRRect(box, _fill);
      _line
        ..color = ZenColors.amber.withValues(alpha: 0.6 + 0.4 * pulse)
        ..strokeWidth = math.max(2, cs * 0.06);
      canvas.drawRRect(box, _line);
    }

    if (draft != null) _draft(canvas, cs, draft);
    final corner = c.corner;
    if (corner != null) {
      final cell = Rect.fromLTWH(corner % n * cs, corner ~/ n * cs, cs, cs);
      _line
        ..color = scheme.primary
        ..strokeWidth = math.max(2, cs * 0.06);
      canvas.drawRRect(_round(cell.deflate(cs * 0.08), cs), _line);
    }

    for (var i = 0; i < n * n; i++) {
      final value = c.puzzle.clues[i];
      if (value == 0) continue;
      final on = c.parcelAt(i);
      final tp = labels.get(
        '$value',
        cs * 0.46,
        on != null && c.puzzle.fits(on) ? ZenColors.ink : scheme.onSurface,
      );
      tp.paint(
        canvas,
        Offset((i % n + 0.5) * cs, (i ~/ n + 0.5) * cs) -
            Offset(tp.width / 2, tp.height / 2),
      );
    }
    if (draft != null) _badge(canvas, cs, draft);
  }

  /// Une parcelle posée : couleur douce si sa surface est celle de son
  /// nombre, teinte neutre sinon.
  void _plot(
    Canvas canvas,
    double cs,
    Parcel p,
    int tint,
    double alpha,
    double scale, {
    double glow = 0,
  }) {
    final fits = c.puzzle.fits(p);
    var color = fits ? ZenColors.regions[tint] : _neutral;
    if (glow > 0) color = Color.lerp(color, Colors.white, 0.45 * glow)!;
    final rect = _rect(p, cs);
    canvas.save();
    if (scale != 1) {
      canvas.translate(rect.center.dx, rect.center.dy);
      canvas.scale(scale);
      canvas.translate(-rect.center.dx, -rect.center.dy);
    }
    _fill.color = color.withValues(alpha: alpha);
    canvas.drawRRect(_round(rect, cs), _fill);

    // Traits des cases, à peine visibles, pour pouvoir compter.
    final edge = fits ? ZenColors.ink : scheme.onSurface;
    _line
      ..color = edge.withValues(alpha: 0.1 * alpha)
      ..strokeWidth = 1;
    for (var k = 1; k < p.width; k++) {
      final x = (p.left + k) * cs;
      canvas.drawLine(
        Offset(x, rect.top + cs * 0.12),
        Offset(x, rect.bottom - cs * 0.12),
        _line,
      );
    }
    for (var k = 1; k < p.height; k++) {
      final y = (p.top + k) * cs;
      canvas.drawLine(
        Offset(rect.left + cs * 0.12, y),
        Offset(rect.right - cs * 0.12, y),
        _line,
      );
    }
    _line
      ..color = edge.withValues(alpha: (fits ? 0.28 : 0.35) * alpha)
      ..strokeWidth = math.max(1.2, cs * 0.035);
    canvas.drawRRect(_round(rect, cs), _line);
    canvas.restore();
  }

  /// Le tracé en cours : vert doux dès que la surface est la bonne.
  void _draft(Canvas canvas, double cs, Parcel p) {
    final color = c.puzzle.fits(p) ? ZenColors.jade : scheme.onSurfaceVariant;
    final box = _round(_rect(p, cs), cs);
    _fill.color = color.withValues(alpha: 0.3);
    canvas.drawRRect(box, _fill);
    _line
      ..color = color
      ..strokeWidth = math.max(2, cs * 0.06);
    canvas.drawRRect(box, _line);
  }

  /// Surface du tracé, sur le bord opposé au doigt pour rester visible.
  void _badge(Canvas canvas, double cs, Parcel p) {
    final n = c.size;
    final fits = c.puzzle.fits(p);
    final fromRow = (c.draftFrom ?? 0) ~/ n;
    final below = fromRow == p.bottom && p.height > 1;
    final rect = _rect(p, cs);
    final tp = labels.get(
      '${p.area}',
      (cs * 0.34).clamp(12.0, 18.0),
      fits ? const Color(0xFF04140F) : scheme.surface,
    );
    final h = tp.height + 4;
    final pill = Rect.fromCenter(
      center: Offset(rect.center.dx, below ? rect.bottom : rect.top),
      width: math.max(h, tp.width + 14),
      height: h,
    );
    _fill.color = fits ? ZenColors.jade : scheme.onSurface;
    canvas.drawRRect(
      RRect.fromRectAndRadius(pill, Radius.circular(h / 2)),
      _fill,
    );
    tp.paint(canvas, pill.center - Offset(tp.width / 2, tp.height / 2));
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
                'ligne ${i ~/ n + 1}, colonne ${i % n + 1}, ${_stateLabel(i)}',
            button: true,
            textDirection: TextDirection.ltr,
            onTap: () => c.tap(i),
          ),
        ),
    ];
  };

  String _stateLabel(int i) {
    final value = c.puzzle.clues[i];
    final number = value == 0 ? '' : 'nombre $value, ';
    if (c.corner == i) return '${number}premier coin';
    final p = c.parcelAt(i);
    if (p == null) return '${number}libre';
    return '${number}parcelle de ${p.area} cases'
        '${c.puzzle.fits(p) ? '' : ', à revoir'}';
  }

  @override
  bool shouldRebuildSemantics(_ParcelsPainter old) => true;

  @override
  bool shouldRepaint(_ParcelsPainter old) =>
      old.c != c || old.scheme != scheme || old.fx != fx;
}
