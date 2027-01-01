import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../state/sudoku_controller.dart';

class SudokuBoardView extends StatefulWidget {
  const SudokuBoardView({super.key, required this.controller});

  final SudokuController controller;

  @override
  State<SudokuBoardView> createState() => _SudokuBoardViewState();
}

class _SudokuBoardViewState extends State<SudokuBoardView>
    with TickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 750),
  );
  late final AnimationController _pop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 340),
  );
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 460),
  );
  late int _placeSeq = widget.controller.placeSeq;
  late int _errorSeq = widget.controller.errorSeq;
  bool _reduceMotion = false;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChange);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    // Mode réduit activé en cours de partie : plus d'apparition à rejouer.
    if (_reduceMotion) _intro.value = 1;
    if (!_started) {
      _started = true;
      _reduceMotion ? _intro.value = 1 : _intro.forward();
    }
  }

  void _onChange() {
    final c = widget.controller;
    if (c.placeSeq != _placeSeq) {
      _placeSeq = c.placeSeq;
      _reduceMotion ? _pop.value = 1 : _pop.forward(from: 0);
    }
    if (c.errorSeq != _errorSeq) {
      _errorSeq = c.errorSeq;
      _reduceMotion ? _shake.value = 1 : _shake.forward(from: 0);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChange);
    _intro.dispose();
    _pop.dispose();
    _shake.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final controller = widget.controller;
    final curved = CurvedAnimation(parent: _intro, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: curved,
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.94, end: 1).animate(curved),
        child: AspectRatio(
          aspectRatio: 1,
          child: LayoutBuilder(
            builder: (context, box) {
              final cell = box.maxWidth / controller.size;
              return GestureDetector(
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
                child: CustomPaint(
                  size: Size.square(box.maxWidth),
                  painter: _SudokuPainter(
                    controller,
                    theme.colorScheme,
                    intro: _intro,
                    pop: _pop,
                    shake: _shake,
                    reduceMotion: _reduceMotion,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _SudokuPainter extends CustomPainter {
  _SudokuPainter(
    this.c,
    this.scheme, {
    required this.intro,
    required this.pop,
    required this.shake,
    required this.reduceMotion,
  }) : super(repaint: Listenable.merge([c, intro, pop, shake]));

  final SudokuController c;
  final ColorScheme scheme;
  final Animation<double> intro;
  final Animation<double> pop;
  final Animation<double> shake;
  final bool reduceMotion;

  @override
  void paint(Canvas canvas, Size size) {
    final spec = c.spec;
    final n = spec.size;
    final cs = size.width / n;
    final outer = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(12),
    );
    canvas.save();
    canvas.clipRRect(outer);
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = scheme.surfaceContainer,
    );

    final sel = c.selected;
    final hintCells = c.hint?.cells.toSet() ?? const <int>{};
    final accent = scheme.primary;
    for (var i = 0; i < spec.cellCount; i++) {
      final r = i ~/ n, col = i % n;
      var rect = Rect.fromLTWH(col * cs, r * cs, cs, cs);
      final layers = <Color>[];
      if (spec.irregular) {
        layers.add(
          ZenColors.regions[spec.regions[i] % ZenColors.regions.length]
              .withValues(
                alpha: scheme.brightness == Brightness.dark ? 0.22 : 0.5,
              ),
        );
      }
      if (spec.diagonals && (r == col || r + col == n - 1)) {
        layers.add(accent.withValues(alpha: 0.1));
      }
      final active = c.activeDigit;
      if (sel != null && i != sel) {
        final sr = sel ~/ n, sc = sel % n;
        if (r == sr || col == sc || spec.regions[i] == spec.regions[sel]) {
          layers.add(accent.withValues(alpha: 0.07));
        }
      }
      if (active != null && c.values[i] == active) {
        layers.add(accent.withValues(alpha: 0.28));
      }
      if (i == sel) layers.add(accent.withValues(alpha: 0.32));
      if (hintCells.contains(i)) {
        layers.add(ZenColors.amber.withValues(alpha: 0.35));
      }
      if (c.errorCell == i) {
        // Teinte douce qui pulse puis se pose, avec une courte secousse.
        final t = shake.value;
        final decay = 1 - t;
        // Sans animation, la teinte reste comme seul signal de l'erreur.
        final fade = reduceMotion ? 1.0 : 1 - t * t;
        layers.add(
          ZenColors.error.withValues(alpha: (0.3 + 0.25 * decay) * fade),
        );
        rect = rect.shift(
          Offset(math.sin(t * math.pi * 6) * decay * cs * 0.07, 0),
        );
      }
      for (final color in layers) {
        canvas.drawRect(rect, Paint()..color = color);
      }
    }

    final thin = Paint()
      ..color = scheme.outlineVariant
      ..strokeWidth = 1;
    for (var k = 1; k < n; k++) {
      canvas.drawLine(Offset(k * cs, 0), Offset(k * cs, size.height), thin);
      canvas.drawLine(Offset(0, k * cs), Offset(size.width, k * cs), thin);
    }
    final thick = Paint()
      ..color = scheme.outline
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

    final noteCols = n == 9 ? 3 : 3;
    final noteRows = n == 9 ? 3 : 2;
    for (var i = 0; i < spec.cellCount; i++) {
      final r = i ~/ n, col = i % n;
      final v = c.values[i];
      // Apparition en vague depuis le coin haut-gauche.
      final wave = ((intro.value * 1.7 - (r + col) / (2 * n)) / 0.7).clamp(
        0.0,
        1.0,
      );
      if (v != 0) {
        var alpha = wave;
        var scale = 1.0;
        if (i == c.lastPlaced && pop.value < 1) {
          final t = pop.value;
          scale = 0.55 + 0.45 * Curves.easeOutBack.transform(t);
          alpha = math.min(
            alpha,
            Curves.easeOut.transform((t * 2).clamp(0, 1)),
          );
        }
        _text(
          canvas,
          '$v',
          Offset((col + 0.5) * cs, (r + 0.5) * cs),
          cs * 0.58,
          (c.isGiven(i) ? scheme.onSurface : accent).withValues(alpha: alpha),
          c.isGiven(i) ? FontWeight.w600 : FontWeight.w500,
          scale: scale,
        );
      } else if (c.errorCell == i && c.errorDigit != null && shake.value < 1) {
        // Le chiffre refusé tremble puis s'efface.
        final t = shake.value;
        _text(
          canvas,
          '${c.errorDigit}',
          Offset(
            (col + 0.5) * cs + math.sin(t * math.pi * 6) * (1 - t) * cs * 0.07,
            (r + 0.5) * cs,
          ),
          cs * 0.58,
          ZenColors.error.withValues(alpha: (1 - t * t).clamp(0, 1)),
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
          final isActive = d == c.activeDigit;
          if (isActive) {
            canvas.drawCircle(
              center,
              cs * 0.15,
              Paint()..color = accent.withValues(alpha: 0.3),
            );
          }
          _text(
            canvas,
            '$d',
            center,
            cs * 0.26,
            isActive ? accent : scheme.onSurfaceVariant,
            isActive ? FontWeight.w800 : FontWeight.w500,
          );
        }
      }
    }
    canvas.restore();
    canvas.drawRRect(
      outer,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0
        ..color = Colors.transparent,
    );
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
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(color: color, fontSize: fontSize, fontWeight: weight),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    canvas.save();
    canvas.translate(center.dx, center.dy);
    if (scale != 1) canvas.scale(scale);
    tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SudokuPainter old) =>
      old.c != c ||
      old.scheme != scheme ||
      old.reduceMotion != reduceMotion;
}
