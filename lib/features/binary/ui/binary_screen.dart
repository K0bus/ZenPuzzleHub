import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/engine/game_controller.dart';
import '../../../core/engine/game_session.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/game_scaffold.dart';
import '../../../core/widgets/puzzle_loader.dart';
import '../engine/binary_engine.dart';
import '../state/binary_controller.dart';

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
  late final BinaryController _c = BinaryController(widget.puzzle);
  late final AnimationController _wave = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  );
  bool _wasOver = false;

  @override
  void initState() {
    super.initState();
    _c.addListener(_onChange);
  }

  void _onChange() {
    if (_c.status == GameStatus.won && !_wasOver) {
      _wasOver = true;
      if (!MediaQuery.disableAnimationsOf(context)) _wave.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.removeListener(_onChange);
    _wave.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GameScaffold(
    session: widget.session,
    controller: _c,
    winDelay: const Duration(milliseconds: 1000),
    help: 'Touche pour alterner : soleil, lune, vide',
    actions: () => [
      GameAction(
        icon: Icons.undo_rounded,
        label: 'Annuler',
        onTap: _c.canUndo ? _c.undo : null,
      ),
    ],
    board: ListenableBuilder(
      listenable: Listenable.merge([_c, _wave]),
      builder: (context, _) => _Board(
        c: _c,
        wave: _wave.value,
        reduced: MediaQuery.disableAnimationsOf(context),
      ),
    ),
  );
}

class _Board extends StatelessWidget {
  const _Board({required this.c, required this.wave, required this.reduced});

  final BinaryController c;
  final double wave;
  final bool reduced;

  @override
  Widget build(BuildContext context) {
    final n = c.size;
    final scheme = Theme.of(context).colorScheme;
    final hinted = c.hint?.cells.toSet() ?? const <int>{};
    final ms = Duration(milliseconds: reduced ? 0 : 260);
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, box) {
          final cs = box.maxWidth / n;
          return Stack(
            children: [
              for (var i = 0; i < n * n; i++)
                Positioned(
                  left: (i % n) * cs,
                  top: (i ~/ n) * cs,
                  width: cs,
                  height: cs,
                  child: _cell(i, cs, scheme, hinted, ms),
                ),
              for (var i = 0; i < c.puzzle.hSigns.length; i++)
                if (c.puzzle.hSigns[i] != 0)
                  _sign(
                    c.puzzle.hSigns[i],
                    ((i % (n - 1)) + 1) * cs,
                    ((i ~/ (n - 1)) + 0.5) * cs,
                    cs,
                    scheme,
                  ),
              for (var i = 0; i < c.puzzle.vSigns.length; i++)
                if (c.puzzle.vSigns[i] != 0)
                  _sign(
                    c.puzzle.vSigns[i],
                    ((i % n) + 0.5) * cs,
                    ((i ~/ n) + 1) * cs,
                    cs,
                    scheme,
                  ),
            ],
          );
        },
      ),
    );
  }

  Widget _sign(int s, double x, double y, double cs, ColorScheme scheme) {
    final d = cs * 0.3;
    return Positioned(
      left: x - d / 2,
      top: y - d / 2,
      width: d,
      height: d,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.surface,
            shape: BoxShape.circle,
            border: Border.all(color: scheme.outlineVariant, width: 1.5),
          ),
          child: Center(
            child: Text(
              s == signSame ? '=' : '×',
              style: TextStyle(
                fontSize: d * 0.78,
                height: 1,
                fontWeight: FontWeight.w700,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _cell(
    int i,
    double cs,
    ColorScheme scheme,
    Set<int> hinted,
    Duration ms,
  ) {
    final v = c.cells[i];
    final given = c.isGiven(i);
    final bad = c.conflicts.contains(i);
    var bg = given
        ? scheme.surfaceContainerHighest
        : scheme.surfaceContainerHigh;
    if (bad) bg = ZenColors.error.withValues(alpha: 0.22);
    if (hinted.contains(i)) bg = ZenColors.amber.withValues(alpha: 0.35);
    // Vague de victoire : chaque case gonfle un instant, en diagonale.
    var pulse = 1.0;
    if (wave > 0 && wave < 1) {
      final t = (wave * 1.6 - (i % c.size + i ~/ c.size) / (c.size * 2) * 0.6)
          .clamp(0.0, 1.0);
      pulse = 1 + 0.14 * math.sin(t * math.pi);
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => c.tap(i),
      child: Transform.scale(
        scale: pulse,
        child: AnimatedContainer(
          duration: ms,
          curve: Curves.easeOutCubic,
          margin: EdgeInsets.all(cs * 0.05),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(cs * 0.24),
          ),
          child: AnimatedSwitcher(
            duration: ms,
            switchInCurve: Curves.easeOutBack,
            switchOutCurve: Curves.easeIn,
            transitionBuilder: (child, anim) => ScaleTransition(
              scale: anim,
              child: FadeTransition(opacity: anim, child: child),
            ),
            child: v == 0
                ? SizedBox.expand(key: ValueKey('empty$i'))
                : SizedBox.expand(
                    key: ValueKey('$i:$v'),
                    child: CustomPaint(
                      painter: _SymbolPainter(v, given: given),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _SymbolPainter extends CustomPainter {
  _SymbolPainter(this.value, {required this.given});

  final int value;
  final bool given;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final o = size.center(Offset.zero);
    if (value == sun) {
      final paint = Paint()..color = _sunColor;
      canvas.drawCircle(o, s * 0.2, paint);
      final ray = Paint()
        ..color = _sunColor
        ..strokeWidth = s * 0.06
        ..strokeCap = StrokeCap.round;
      for (var k = 0; k < 8; k++) {
        final a = k * math.pi / 4;
        final d = Offset(math.cos(a), math.sin(a));
        canvas.drawLine(o + d * (s * 0.3), o + d * (s * 0.38), ray);
      }
    } else {
      final disc = Path()..addOval(Rect.fromCircle(center: o, radius: s * 0.3));
      final bite = Path()
        ..addOval(
          Rect.fromCircle(
            center: o + Offset(s * 0.13, -s * 0.08),
            radius: s * 0.26,
          ),
        );
      canvas.drawPath(
        Path.combine(PathOperation.difference, disc, bite),
        Paint()..color = _moonColor,
      );
    }
  }

  @override
  bool shouldRepaint(_SymbolPainter old) =>
      old.value != value || old.given != given;
}
