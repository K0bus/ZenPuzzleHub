import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/board_semantics.dart';
import '../../../core/widgets/effects_clock.dart';
import '../state/sudoku_controller.dart';
import 'sudoku_effects.dart';

class SudokuBoardView extends StatefulWidget {
  const SudokuBoardView({super.key, required this.controller});

  final SudokuController controller;

  @override
  State<SudokuBoardView> createState() => _SudokuBoardViewState();
}

class _SudokuBoardViewState extends State<SudokuBoardView>
    with SingleTickerProviderStateMixin {
  late final EffectsClock _clock = EffectsClock(this)
    ..continuous = () => widget.controller.hint != null;
  late final SudokuEffects _fx;
  final _glyphs = _Glyphs();
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _fx = SudokuEffects(_clock, widget.controller);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // « Réduire les animations » : tout s'affiche directement.
    _clock.enabled = !MediaQuery.disableAnimationsOf(context);
    if (!_started) {
      _started = true;
      // Une partie reprise s'affiche telle qu'on l'a laissée.
      if (!widget.controller.resumed) _fx.startIntro();
    }
  }

  @override
  void dispose() {
    _fx.dispose();
    _clock.dispose();
    _glyphs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final controller = widget.controller;
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, box) {
          final cell = box.maxWidth / controller.size;
          return GestureDetector(
            // Chaque case a sa propre action (semanticsBuilder du peintre).
            excludeFromSemantics: true,
            onTapDown: (d) {
              final c = (d.localPosition.dx / cell).floor().clamp(
                0,
                controller.size - 1,
              );
              final r = (d.localPosition.dy / cell).floor().clamp(
                0,
                controller.size - 1,
              );
              controller.select(r * controller.size + c);
            },
            child: RepaintBoundary(
              // Un nouveau peintre à chaque coup, pour que les libellés
              // d'accessibilité suivent l'état.
              child: ListenableBuilder(
                listenable: controller,
                builder: (context, _) => CustomPaint(
                  size: Size.square(box.maxWidth),
                  painter: _SudokuPainter(controller, scheme, _fx, _glyphs),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Cache des `TextPainter` des chiffres et des notes : un par (texte, taille,
/// couleur, graisse) au lieu d'un par case et par image. L'opacité est
/// quantifiée (16 pas) pour borner le nombre d'entrées pendant les fondus.
class _Glyphs {
  final Map<String, TextPainter> _cache = {};

  TextPainter get(String s, double size, Color color, FontWeight weight) {
    final q = (color.a * 16).round() / 16;
    final tinted = color.withValues(alpha: q);
    final key =
        '$s|${(size * 10).round()}|${tinted.toARGB32()}|${weight.value}';
    final hit = _cache[key];
    if (hit != null) return hit;
    if (_cache.length > 600) _clear();
    return _cache[key] = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(color: tinted, fontSize: size, fontWeight: weight),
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

class _SudokuPainter extends CustomPainter {
  _SudokuPainter(this.c, this.scheme, this.fx, this.glyphs)
    : _spoken = [
        ...c.values,
        ...c.notes,
        c.selected,
        c.errorCell,
        c.errorDigit,
        c.hint,
      ],
      super(repaint: Listenable.merge([c, fx.clock]));

  final SudokuController c;
  final ColorScheme scheme;
  final SudokuEffects fx;
  final _Glyphs glyphs;

  /// État lu par le lecteur d'écran : les libellés ne sont refaits que s'il
  /// change, jamais pendant une animation.
  final List<Object?> _spoken;

  final Paint _fill = Paint();
  late final List<double> _halo = List.filled(c.spec.cellCount, 0);

  void _rect(Canvas canvas, Rect rect, Color color) {
    _fill.color = color;
    canvas.drawRect(rect, _fill);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final clock = fx.clock;
    final spec = c.spec;
    final n = spec.size;
    final cs = size.width / n;
    final intro = clock.phase(fx.introAt, SudokuEffects.introSeconds);
    final g = Curves.easeOutCubic.transform(intro);
    Color fade(Color color) =>
        g >= 1 ? color : color.withValues(alpha: color.a * g);
    final outer = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(12),
    );
    canvas.save();
    if (g < 1) {
      final s = 0.94 + 0.06 * g;
      canvas.translate(size.width / 2, size.height / 2);
      canvas.scale(s);
      canvas.translate(-size.width / 2, -size.height / 2);
    }
    canvas.clipRRect(outer);
    _rect(canvas, Offset.zero & size, fade(scheme.surfaceContainer));

    // Halos de complétion : balayage case par case le long du groupe.
    final haloOn = clock.enabled && fx.doneAt.isNotEmpty;
    if (haloOn) {
      _halo.fillRange(0, _halo.length, 0);
      for (final e in fx.doneAt.entries) {
        final cells = c.units[e.key].cells;
        final m = cells.length;
        for (var k = 0; k < m; k++) {
          final local =
              (clock.now - e.value - SudokuEffects.sweepSeconds / m * k) /
              SudokuEffects.haloSeconds;
          if (local <= 0 || local >= 1) continue;
          final v = 0.5 * math.sin(math.pi * local);
          if (v > _halo[cells[k]]) _halo[cells[k]] = v;
        }
      }
    }
    // Vague de victoire : une pulsation par ligne.
    final wonAt = fx.wonAt;
    double winOf(int row) {
      if (wonAt == null || !clock.enabled) return 0;
      final local =
          (clock.now - wonAt - row * SudokuEffects.winStagger) /
          SudokuEffects.winPulseSeconds;
      return local <= 0 || local >= 1 ? 0 : math.sin(math.pi * local);
    }

    final errT = clock.phase(fx.errorAt, SudokuEffects.errorSeconds);
    final sel = c.selected;
    // Cases liées : ligne, colonne, zone, diagonales et sauts de cavalier.
    final linked = sel == null ? const <int>{} : c.peers[sel].toSet();
    final active = c.activeDigit;
    final accent = scheme.primary;
    final hintAlpha = 0.2 + 0.15 * fx.hintPulse;
    for (var i = 0; i < spec.cellCount; i++) {
      final r = i ~/ n, col = i % n;
      var rect = Rect.fromLTWH(col * cs, r * cs, cs, cs);
      final isError = c.errorCell == i;
      if (isError) {
        // Courte secousse, qui s'éteint avec la teinte.
        rect = rect.shift(
          Offset(math.sin(errT * math.pi * 6) * (1 - errT) * cs * 0.07, 0),
        );
      }
      if (spec.irregular) {
        _rect(
          canvas,
          rect,
          fade(
            ZenColors.regions[spec.regions[i] % ZenColors.regions.length]
                .withValues(
                  alpha: scheme.brightness == Brightness.dark ? 0.22 : 0.5,
                ),
          ),
        );
      }
      if (spec.diagonals && (r == col || r + col == n - 1)) {
        _rect(canvas, rect, fade(accent.withValues(alpha: 0.1)));
      }
      if (linked.contains(i)) {
        _rect(canvas, rect, fade(accent.withValues(alpha: 0.07)));
      }
      if (active != null && c.values[i] == active) {
        _rect(canvas, rect, fade(accent.withValues(alpha: 0.28)));
      }
      if (i == sel) _rect(canvas, rect, fade(accent.withValues(alpha: 0.32)));
      if (fx.hinted.contains(i)) {
        _rect(canvas, rect, fade(ZenColors.amber.withValues(alpha: hintAlpha)));
      }
      if (haloOn && _halo[i] > 0) {
        _rect(canvas, rect, accent.withValues(alpha: _halo[i]));
      }
      final win = winOf(r);
      if (win > 0) _rect(canvas, rect, accent.withValues(alpha: 0.3 * win));
      if (isError) {
        // Sans animation, la teinte reste comme seul signal de l'erreur.
        final fadeOut = clock.enabled ? 1 - errT * errT : 1.0;
        _rect(
          canvas,
          rect,
          ZenColors.error.withValues(
            alpha: (0.3 + 0.25 * (1 - errT)) * fadeOut,
          ),
        );
      }
    }

    final thin = Paint()
      ..color = fade(scheme.outlineVariant)
      ..strokeWidth = 1;
    for (var k = 1; k < n; k++) {
      canvas.drawLine(Offset(k * cs, 0), Offset(k * cs, size.height), thin);
      canvas.drawLine(Offset(0, k * cs), Offset(size.width, k * cs), thin);
    }
    final thick = Paint()
      ..color = fade(scheme.outline)
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < spec.cellCount; i++) {
      final r = i ~/ n, col = i % n;
      if (col < n - 1 && spec.regions[i] != spec.regions[i + 1]) {
        canvas.drawLine(
          Offset((col + 1) * cs, r * cs),
          Offset((col + 1) * cs, (r + 1) * cs),
          thick,
        );
      }
      if (r < n - 1 && spec.regions[i] != spec.regions[i + n]) {
        canvas.drawLine(
          Offset(col * cs, (r + 1) * cs),
          Offset((col + 1) * cs, (r + 1) * cs),
          thick,
        );
      }
    }

    const noteCols = 3;
    final noteRows = n == 9 ? 3 : 2;
    for (var i = 0; i < spec.cellCount; i++) {
      final r = i ~/ n, col = i % n;
      final v = c.values[i];
      // Apparition en vague depuis le coin haut-gauche.
      final wave = ((intro * 1.7 - (r + col) / (2 * n)) / 0.7).clamp(0.0, 1.0);
      if (v != 0) {
        var alpha = wave;
        var scale = 1.0 + 0.15 * winOf(r);
        final pt = clock.phase(fx.popAt[i], SudokuEffects.popSeconds);
        if (pt < 1) {
          scale = 0.55 + 0.45 * Curves.easeOutBack.transform(pt);
          alpha = math.min(
            alpha,
            Curves.easeOut.transform((pt * 2).clamp(0, 1)),
          );
        }
        final tint = c.isGiven(i) ? scheme.onSurface : accent;
        _text(
          canvas,
          '$v',
          Offset((col + 0.5) * cs, (r + 0.5) * cs),
          cs * 0.58,
          tint.withValues(alpha: alpha * g),
          c.isGiven(i) ? FontWeight.w600 : FontWeight.w500,
          scale: scale,
        );
      } else if (c.errorCell == i && c.errorDigit != null && errT < 1) {
        // Le chiffre refusé tremble puis s'efface.
        _text(
          canvas,
          '${c.errorDigit}',
          Offset(
            (col + 0.5) * cs +
                math.sin(errT * math.pi * 6) * (1 - errT) * cs * 0.07,
            (r + 0.5) * cs,
          ),
          cs * 0.58,
          ZenColors.error.withValues(alpha: (1 - errT * errT).clamp(0, 1)),
          FontWeight.w500,
        );
      } else if (c.notes[i] != 0) {
        for (var d = 1; d <= n; d++) {
          if (c.notes[i] & (1 << (d - 1)) == 0) continue;
          final nr = (d - 1) ~/ noteCols, nc = (d - 1) % noteCols;
          final center = Offset(
            col * cs + (nc + 0.5) * cs / noteCols,
            r * cs + (nr + 0.5) * cs / noteRows,
          );
          final isActive = d == active;
          if (isActive) {
            _fill.color = fade(accent.withValues(alpha: 0.3));
            canvas.drawCircle(center, cs * 0.15, _fill);
          }
          _text(
            canvas,
            '$d',
            center,
            cs * 0.26,
            fade(isActive ? accent : scheme.onSurfaceVariant),
            isActive ? FontWeight.w800 : FontWeight.w500,
          );
        }
      }
    }
    canvas.restore();
  }

  void _text(
    Canvas canvas,
    String s,
    Offset center,
    double fontSize,
    Color color,
    FontWeight weight, {
    double scale = 1,
  }) {
    final tp = glyphs.get(s, fontSize, color, weight);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    if (scale != 1) canvas.scale(scale);
    tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
    canvas.restore();
  }

  @override
  SemanticsBuilderCallback get semanticsBuilder => (size) {
    final n = c.size;
    final cs = size.width / n;
    final hinted = c.hint?.cells ?? const <int>[];
    return [
      for (var i = 0; i < n * n; i++)
        boardNode(
          Rect.fromLTWH(i % n * cs, i ~/ n * cs, cs, cs),
          cellLabel(i, n, [
            _stateLabel(i),
            if (c.errorCell == i && c.errorDigit != null)
              '${c.errorDigit} refusé',
            // Zones que le numéro de ligne et de colonne ne laisse pas deviner.
            if (c.spec.irregular)
              'zone ${ZenColors.regionNames[c.spec.regions[i] % ZenColors.regionNames.length]}',
            if (c.spec.diagonals &&
                (i ~/ n == i % n || i ~/ n + i % n == n - 1))
              'diagonale',
            if (hinted.contains(i)) 'indice',
          ]),
          selected: c.selected == i,
          onTap: () => c.select(i),
        ),
    ];
  };

  String _stateLabel(int i) {
    final v = c.values[i];
    if (v != 0) return c.isGiven(i) ? '$v, fixe' : '$v';
    final notes = [
      for (var d = 1; d <= c.size; d++)
        if (c.notes[i] & (1 << (d - 1)) != 0) d,
    ];
    return notes.isEmpty ? 'vide' : 'notes ${notes.join(' ')}';
  }

  @override
  bool shouldRebuildSemantics(_SudokuPainter old) =>
      old.c != c || !listEquals(old._spoken, _spoken);

  @override
  bool shouldRepaint(_SudokuPainter old) =>
      old.c != c || old.scheme != scheme || old.fx != fx;
}
