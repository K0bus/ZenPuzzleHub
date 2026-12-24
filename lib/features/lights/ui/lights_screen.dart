import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/engine/game_controller.dart';
import '../../../core/engine/game_session.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/game_scaffold.dart';
import '../../../core/widgets/puzzle_loader.dart';
import '../../../core/widgets/zen_ui.dart';
import '../engine/lights_engine.dart';
import '../state/lights_controller.dart';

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
  late final LightsController _c = LightsController(widget.puzzle);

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
      label: 'Coups',
      value: _c.litCount / (_c.size * _c.size),
      color: ZenColors.amber,
      trailing: '${_c.moves} · objectif ${_c.puzzle.minMoves}',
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

/// Plateau : chaque case garde sa propre luminosité affichée, qui suit l'état
/// réel avec un retard proportionnel à sa distance à la case touchée — une
/// vague de lumière douce.
class _Board extends StatefulWidget {
  const _Board({required this.c});

  final LightsController c;

  @override
  State<_Board> createState() => _BoardState();
}

class _BoardState extends State<_Board> {
  static const _step = Duration(milliseconds: 70);

  late final List<bool> _shown = List<bool>.of(widget.c.lit);
  final _timers = <Timer>[];
  bool _reduced = false;

  @override
  void initState() {
    super.initState();
    widget.c.addListener(_sync);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
  }

  @override
  void dispose() {
    widget.c.removeListener(_sync);
    for (final t in _timers) {
      t.cancel();
    }
    super.dispose();
  }

  void _sync() {
    final c = widget.c;
    final n = c.size;
    final origin = c.lastPressed ?? (n * n) ~/ 2;
    final won = c.status == GameStatus.won;
    for (var i = 0; i < n * n; i++) {
      final want = c.lit[i];
      if (_shown[i] == want) continue;
      final dist = (i ~/ n - origin ~/ n).abs() + (i % n - origin % n).abs();
      if (_reduced) {
        _shown[i] = want;
        continue;
      }
      final delay = _step * (won ? dist : (dist > 0 ? 1 : 0));
      _timers.add(
        Timer(delay, () {
          if (!mounted) return;
          setState(() => _shown[i] = widget.c.lit[i]);
        }),
      );
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final n = c.size;
    final scheme = Theme.of(context).colorScheme;
    final hinted = c.hint?.cells.toSet() ?? const <int>{};
    final won = c.status == GameStatus.won;
    final dur = Duration(milliseconds: _reduced ? 0 : (won ? 600 : 380));
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, box) {
          final cs = box.maxWidth / n;
          return Column(
            children: [
              for (var r = 0; r < n; r++)
                Expanded(
                  child: Row(
                    children: [
                      for (var col = 0; col < n; col++)
                        Expanded(
                          child: _cell(
                            r * n + col,
                            cs,
                            scheme,
                            hinted.contains(r * n + col),
                            dur,
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _cell(
    int i,
    double cs,
    ColorScheme scheme,
    bool hinted,
    Duration dur,
  ) {
    final on = _shown[i];
    return Semantics(
      button: true,
      label: on ? 'Case allumée' : 'Case éteinte',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => widget.c.tap(i),
        child: AnimatedScale(
          scale: on ? 1.0 : 0.92,
          duration: dur,
          curve: Curves.easeOutCubic,
          child: AnimatedContainer(
            duration: dur,
            curve: Curves.easeOutCubic,
            margin: EdgeInsets.all(cs * 0.05),
            decoration: BoxDecoration(
              color: on ? ZenColors.amber : scheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(cs * 0.26),
              border: Border.all(
                color: hinted ? ZenColors.jade : Colors.transparent,
                width: 3,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
