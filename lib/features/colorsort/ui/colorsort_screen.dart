import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/engine/game_controller.dart';
import '../../../core/engine/game_session.dart';
import '../../../core/settings/app_settings.dart';
import '../../../core/widgets/game_scaffold.dart';
import '../../../core/widgets/puzzle_loader.dart';
import '../engine/colorsort_engine.dart';
import '../state/colorsort_controller.dart';
import '../state/colorsort_prefs.dart';
import 'colorsort_painter.dart';

class ColorSortScreen extends StatelessWidget {
  const ColorSortScreen({super.key, required this.session});

  final GameSession session;

  @override
  Widget build(BuildContext context) => PuzzleLoader<ColorSortPuzzle>(
    session: session,
    generate: ColorSortEngine.generate,
    builder: (context, p) => _ColorSortGame(session: session, puzzle: p),
  );
}

class _ColorSortGame extends ConsumerStatefulWidget {
  const _ColorSortGame({required this.session, required this.puzzle});

  final GameSession session;
  final ColorSortPuzzle puzzle;

  @override
  ConsumerState<_ColorSortGame> createState() => _ColorSortGameState();
}

class _ColorSortGameState extends ConsumerState<_ColorSortGame> {
  late final ColorSortController _c = ColorSortController(widget.puzzle);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final localShapes = ref.watch(colorSortShapesProvider);
    // Le réglage global (Réglages) s'ajoute au bouton local, sans le toucher.
    final shapes = localShapes || ref.watch(shapesProvider);
    return GameScaffold(
      session: widget.session,
      controller: _c,
      // Dernier versement (0,34 s + 0,1 s par unité, 0,9 s au plus) puis
      // vague de victoire de 2,2 s : la fenêtre de fin attend la fin visible.
      winDelay: Duration(
        milliseconds:
            (math.min(0.9, 0.34 + 0.1 * _c.capacity) * 1000).round() + 2200,
      ),
      help: 'Touche un tube, puis celui où verser',
      actions: () => [
        GameAction(
          icon: Icons.undo_rounded,
          label: 'Annuler',
          onTap: _c.canUndo ? _c.undo : null,
        ),
        GameAction(
          icon: Icons.add_rounded,
          label: 'Tube',
          onTap: _c.extraUsed ? null : _c.addTube,
        ),
        GameAction(
          icon: Icons.interests_outlined,
          label: 'Formes',
          active: localShapes,
          onTap: ref.read(colorSortShapesProvider.notifier).toggle,
        ),
      ],
      frame: BoardFrame.fill,
      board: ListenableBuilder(
        listenable: _c,
        builder: (context, _) => _Board(c: _c, shapes: shapes),
      ),
    );
  }
}

/// Un seul painter dessine tubes, liquide et filet ; un seul ticker anime
/// la levée, le versement et la victoire, et s'arrête quand tout est posé.
class _Board extends StatefulWidget {
  const _Board({required this.c, required this.shapes});

  final ColorSortController c;
  final bool shapes;

  @override
  State<_Board> createState() => _BoardState();
}

class _BoardState extends State<_Board> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final ValueNotifier<int> _frame = ValueNotifier(0);
  final List<double> _lift = [];
  PourVisual? _pour;
  double _pourT = 1;
  double _pourDur = 0.5;
  double _winT = 0;
  bool _won = false;
  bool _reduced = false;
  int _serial = 0;
  Duration _last = Duration.zero;
  Size _size = Size.zero;

  /// Appuis reçus pendant un versement : rejoués dans l'ordre une fois le
  /// liquide posé, pour que l'animation ne saute jamais.
  final List<int> _queue = [];
  static const _maxQueued = 3;

  ColorSortController get _c => widget.c;

  @override
  void initState() {
    super.initState();
    _serial = _c.pourSerial;
    _c.addListener(_onGame);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
  }

  @override
  void dispose() {
    _c.removeListener(_onGame);
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  bool get _busy => _pour != null && _pourT < 1;

  void _onTube(int i) {
    if (i < 0 || i >= _c.tubes.length) return;
    if (_busy) {
      if (_queue.length < _maxQueued) {
        _queue.add(i);
      } else {
        // File pleine : le dernier appui remplace le précédent.
        _queue[_queue.length - 1] = i;
      }
      return;
    }
    _c.tap(i);
  }

  /// Rejoue les appuis en attente, jusqu'au prochain versement.
  void _drain() {
    while (_queue.isNotEmpty && !_busy && !_c.isOver) {
      final i = _queue.removeAt(0);
      if (i < _c.tubes.length) _c.tap(i);
    }
    if (_c.isOver) _queue.clear();
  }

  double _target(int i) =>
      _c.selected == i || (_pour != null && _pourT < 1 && _pour!.src == i)
      ? 1.0
      : 0.0;

  void _onGame() {
    if (_c.pourSerial != _serial) {
      _serial = _c.pourSerial;
      final p = _c.lastPour!;
      final undo = _c.lastWasUndo;
      _pour = (
        src: undo ? p.to : p.from,
        dst: undo ? p.from : p.to,
        count: p.count,
        color: p.color,
      );
      // Annuler rend la main tout de suite : rien ne reste en attente.
      if (undo) _queue.clear();
      _pourT = _reduced ? 1 : 0;
      if (_reduced) _pour = null;
      _pourDur = math.min(0.9, 0.34 + 0.1 * p.count);
    }
    if (_c.status == GameStatus.won && !_won) {
      _won = true;
      _winT = _reduced ? 1 : 0;
    }
    _sync();
    _frame.value++;
    if (!_reduced) _wake();
  }

  void _sync() {
    while (_lift.length < _c.tubes.length) {
      _lift.add(0);
    }
    if (_reduced) {
      for (var i = 0; i < _lift.length; i++) {
        _lift[i] = _target(i);
      }
    }
  }

  void _wake() {
    if (_ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  void _tick(Duration elapsed) {
    if (!mounted) return;
    final dt = math.max(
      0.0,
      math.min((elapsed - _last).inMicroseconds / 1e6, 0.05),
    );
    _last = elapsed;
    var busy = false;
    if (_pour != null) {
      _pourT = math.min(1, _pourT + dt / _pourDur);
      if (_pourT >= 1) _pour = null;
    }
    // Les appuis en attente repartent dès que le liquide est posé.
    _drain();
    if (_busy) busy = true;
    final k = 1 - math.exp(-dt * 16);
    for (var i = 0; i < _lift.length; i++) {
      final target = _target(i);
      final d = target - _lift[i];
      if (d.abs() < 0.003) {
        _lift[i] = target;
      } else {
        _lift[i] += d * k;
        busy = true;
      }
    }
    // La vague ne part qu'une fois le dernier versement posé.
    if (_won && _winT < 1 && !_busy) {
      _winT = math.min(1, _winT + dt / 2.2);
      busy = true;
    }
    _frame.value++;
    if (!busy) _ticker.stop();
  }

  @override
  Widget build(BuildContext context) {
    _sync();
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, box) {
        _size = Size(
          box.maxWidth.isFinite ? box.maxWidth : 320,
          box.maxHeight.isFinite ? box.maxHeight : 420,
        );
        return SizedBox(
          width: _size.width,
          height: _size.height,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) {
              final i = SortLayout(
                _size,
                _c.tubes.length,
                _c.capacity,
              ).tubeAt(d.localPosition);
              if (i != null) _onTube(i);
            },
            // Le painter est recréé à chaque image : versement, levée et
            // victoire lui sont passés par valeur (sinon ils restent figés).
            child: ValueListenableBuilder<int>(
              valueListenable: _frame,
              builder: (context, _, _) => CustomPaint(
                size: _size,
                painter: ColorSortPainter(
                  repaint: _frame,
                  tubes: _c.tubes,
                  capacity: _c.capacity,
                  scheme: scheme,
                  lifts: _lift,
                  selected: _c.selected,
                  hint: _c.hint?.cells ?? const [],
                  shapes: widget.shapes,
                  pour: _pour,
                  pourT: _pourT,
                  winT: _won ? _winT : 0,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
