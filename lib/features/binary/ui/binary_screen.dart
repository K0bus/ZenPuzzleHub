import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../../../core/engine/game_session.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/board_semantics.dart';
import '../../../core/widgets/effects_clock.dart';
import '../../../core/widgets/game_scaffold.dart';
import '../../../core/widgets/puzzle_loader.dart';
import '../engine/binary_engine.dart';
import '../state/binary_controller.dart';
import 'binary_effects.dart';

const _sunColor = Color(0xFFF2B84B);
const _moonColor = Color(0xFF8FA3E8);

class BinaryScreen extends StatelessWidget {
  const BinaryScreen({super.key, required this.session});

  final GameSession session;

  @override
  Widget build(BuildContext context) => PuzzleLoader<BinaryPuzzle>(
    session: session,
    generate: BinaryEngine.generate,
    builder: (context, p) => _BinaryGame(session: session, puzzle: p),
  );
}

class _BinaryGame extends StatefulWidget {
  const _BinaryGame({required this.session, required this.puzzle});

  final GameSession session;
  final BinaryPuzzle puzzle;

  @override
  State<_BinaryGame> createState() => _BinaryGameState();
}

class _BinaryGameState extends State<_BinaryGame>
    with SingleTickerProviderStateMixin {
  late final BinaryController _c = BinaryController(widget.puzzle)
    ..resume(widget.session.saved);
  late final EffectsClock _clock = EffectsClock(this)
    ..continuous = () => _c.hint != null;
  late final BinaryEffects _fx;
  final _signs = _SignGlyphs();

  @override
  void initState() {
    super.initState();
    _fx = BinaryEffects(_clock, _c);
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
    _signs.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GameScaffold(
      session: widget.session,
      controller: _c,
      winDelay: const Duration(milliseconds: 1250),
      help: 'Touche pour alterner : soleil, lune, vide',
      actions: () => [
        GameAction(
          icon: Icons.undo_rounded,
          label: 'Annuler',
          onTap: _c.canUndo ? _c.undo : null,
        ),
      ],
      board: AspectRatio(
        aspectRatio: 1,
        child: LayoutBuilder(
          builder: (context, box) {
            final n = _c.size;
            final cs = box.maxWidth / n;
            return GestureDetector(
              // Chaque case a sa propre action (semanticsBuilder du peintre).
              excludeFromSemantics: true,
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) {
                final col = (d.localPosition.dx / cs).floor().clamp(0, n - 1);
                final row = (d.localPosition.dy / cs).floor().clamp(0, n - 1);
                _c.tap(row * n + col);
              },
              child: RepaintBoundary(
                // Un nouveau peintre à chaque coup, pour que les libellés
                // d'accessibilité suivent l'état.
                child: ListenableBuilder(
                  listenable: _c,
                  builder: (context, _) => CustomPaint(
                    size: Size.square(box.maxWidth),
                    painter: _BinaryPainter(_c, scheme, _fx, _signs),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Cache des `TextPainter` des signes « = » et « × » entre les cases.
class _SignGlyphs {
  final Map<String, TextPainter> _cache = {};

  TextPainter get(bool same, double size, Color color) {
    final key = '$same|${(size * 10).round()}|${color.toARGB32()}';
    return _cache[key] ??= TextPainter(
      text: TextSpan(
        text: same ? '=' : '×',
        style: TextStyle(
          fontSize: size,
          height: 1,
          fontWeight: FontWeight.w700,
          color: color,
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

class _BinaryPainter extends CustomPainter {
  _BinaryPainter(this.c, this.scheme, this.fx, this.signs)
    : _spoken = [...c.cells, c.hint],
      super(repaint: Listenable.merge([c, fx.clock]));

  final BinaryController c;
  final ColorScheme scheme;
  final BinaryEffects fx;
  final _SignGlyphs signs;

  /// État lu par le lecteur d'écran : les libellés ne sont refaits que s'il
  /// change, jamais pendant une animation.
  final List<Object?> _spoken;

  final Paint _fill = Paint();
  final Paint _ray = Paint()..strokeCap = StrokeCap.round;

  /// Croissant pour une case de côté 1 : calculé une fois, mis à l'échelle.
  static final Path _moon = Path.combine(
    PathOperation.difference,
    Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: 0.3)),
    Path()..addOval(
      Rect.fromCircle(center: const Offset(0.13, -0.08), radius: 0.26),
    ),
  );

  @override
  void paint(Canvas canvas, Size size) {
    final clock = fx.clock;
    final n = c.size;
    final cs = size.width / n;
    final hinted = fx.hinted;
    final hintAlpha = 0.22 + 0.13 * fx.hintPulse;
    final wave = clock.phase(fx.wonAt, BinaryEffects.winSeconds);
    for (var i = 0; i < n * n; i++) {
      final r = i ~/ n, col = i % n;
      final given = c.isGiven(i);
      var base = given
          ? scheme.surfaceContainerHighest
          : scheme.surfaceContainerHigh;
      var shake = 0.0;
      if (c.conflicts.contains(i)) {
        final p = clock.phase(fx.conflictAt[i], BinaryEffects.conflictSeconds);
        base = Color.lerp(
          base,
          ZenColors.error.withValues(alpha: 0.22),
          Curves.easeOutCubic.transform(p),
        )!;
        shake = math.sin(p * math.pi * 6) * (1 - p) * cs * 0.05;
      }
      if (hinted.contains(i)) {
        base = ZenColors.amber.withValues(alpha: hintAlpha);
      }
      // Vague de victoire : chaque case gonfle un instant, en diagonale.
      var pulse = 1.0;
      if (wave > 0 && wave < 1) {
        final t = (wave * 1.6 - (col + r) / (n * 2) * 0.6).clamp(0.0, 1.0);
        pulse = 1 + 0.14 * math.sin(t * math.pi);
      }
      final center = Offset((col + 0.5) * cs + shake, (r + 0.5) * cs);
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.scale(pulse);
      final m = cs * 0.05;
      final side = cs - 2 * m;
      final rect = Rect.fromLTWH(-side / 2, -side / 2, side, side);
      _fill.color = base;
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(cs * 0.24)),
        _fill,
      );
      final gone = fx.goneValue[i];
      if (gone != null) {
        final p = clock.phase(fx.goneAt[i], BinaryEffects.popSeconds);
        if (p < 1) {
          final k = 1 - Curves.easeIn.transform(p);
          _symbol(canvas, gone, side, k, k);
        }
      }
      final v = c.cells[i];
      if (v != 0) {
        final p = clock.phase(fx.setAt[i], BinaryEffects.popSeconds);
        final k = Curves.easeOutBack.transform(p);
        _symbol(canvas, v, side, k, k.clamp(0.0, 1.0));
      }
      canvas.restore();
    }
    _drawSigns(canvas, n, cs);
  }

  /// Soleil ou lune centrés sur l'origine, dans une case de côté [s].
  void _symbol(Canvas canvas, int value, double s, double scale, double a) {
    if (scale <= 0 || a <= 0) return;
    canvas.save();
    canvas.scale(scale);
    if (value == sun) {
      final color = _sunColor.withValues(alpha: a);
      _fill.color = color;
      canvas.drawCircle(Offset.zero, s * 0.2, _fill);
      _ray
        ..color = color
        ..strokeWidth = s * 0.06;
      for (var k = 0; k < 8; k++) {
        final ang = k * math.pi / 4;
        final d = Offset(math.cos(ang), math.sin(ang));
        canvas.drawLine(d * (s * 0.3), d * (s * 0.38), _ray);
      }
    } else {
      _fill.color = _moonColor.withValues(alpha: a);
      canvas.scale(s);
      canvas.drawPath(_moon, _fill);
    }
    canvas.restore();
  }

  void _drawSigns(Canvas canvas, int n, double cs) {
    for (var i = 0; i < c.puzzle.hSigns.length; i++) {
      final s = c.puzzle.hSigns[i];
      if (s == 0) continue;
      final x = ((i % (n - 1)) + 1) * cs;
      _sign(canvas, s, x, ((i ~/ (n - 1)) + 0.5) * cs, cs);
    }
    for (var i = 0; i < c.puzzle.vSigns.length; i++) {
      final s = c.puzzle.vSigns[i];
      if (s == 0) continue;
      _sign(canvas, s, ((i % n) + 0.5) * cs, ((i ~/ n) + 1) * cs, cs);
    }
  }

  void _sign(Canvas canvas, int s, double x, double y, double cs) {
    final d = cs * 0.3;
    final at = Offset(x, y);
    _fill.color = scheme.surface;
    canvas.drawCircle(at, d / 2, _fill);
    _ray
      ..color = scheme.outlineVariant
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(at, d / 2 - 0.75, _ray);
    _ray.style = PaintingStyle.fill;
    final tp = signs.get(s == signSame, d * 0.78, scheme.onSurfaceVariant);
    tp.paint(canvas, at - Offset(tp.width / 2, tp.height / 2));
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
            switch (c.cells[i]) {
              0 => 'vide',
              sun => 'soleil',
              _ => 'lune',
            },
            if (c.isGiven(i)) 'fixe',
            if (c.conflicts.contains(i)) 'en conflit',
            ..._signLabels(i),
            if (hinted.contains(i)) 'indice',
          ]),
          onTap: () => c.tap(i),
        ),
    ];
  };

  /// Signes qui relient la case [i] à ses voisines (« pareil à droite »).
  List<String> _signLabels(int i) {
    final n = c.size, r = i ~/ n, col = i % n;
    final h = c.puzzle.hSigns, v = c.puzzle.vSigns;
    String text(int sign, String where) => switch (sign) {
      0 => '',
      signSame => 'pareil $where',
      _ => 'différent $where',
    };
    return [
      if (r > 0) text(v[i - n], 'en haut'),
      if (col < n - 1) text(h[r * (n - 1) + col], 'à droite'),
      if (r < n - 1) text(v[i], 'en bas'),
      if (col > 0) text(h[r * (n - 1) + col - 1], 'à gauche'),
    ];
  }

  @override
  bool shouldRebuildSemantics(_BinaryPainter old) =>
      old.c != c || !listEquals(old._spoken, _spoken);

  @override
  bool shouldRepaint(_BinaryPainter old) =>
      old.c != c || old.scheme != scheme || old.fx != fx;
}
