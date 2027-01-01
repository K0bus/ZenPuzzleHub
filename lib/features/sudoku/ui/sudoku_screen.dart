import 'package:material_ui/material_ui.dart';

import '../../../core/engine/game_session.dart';
import '../../../core/widgets/game_scaffold.dart';
import '../../../core/widgets/pressable.dart';
import '../../../core/widgets/puzzle_loader.dart';
import '../engine/sudoku_engine.dart';
import '../state/sudoku_controller.dart';
import 'sudoku_board.dart';

class SudokuScreen extends StatelessWidget {
  const SudokuScreen({super.key, required this.session});

  final GameSession session;

  @override
  Widget build(BuildContext context) => PuzzleLoader<SudokuPuzzle>(
    session: session,
    generate: SudokuEngine.generate,
    // Génération en ~1 à 30 ms : plus rapide qu'un lancement d'isolate.
    synchronous: true,
    builder: (context, puzzle) => _SudokuGame(session: session, puzzle: puzzle),
  );
}

class _SudokuGame extends StatefulWidget {
  const _SudokuGame({required this.session, required this.puzzle});

  final GameSession session;
  final SudokuPuzzle puzzle;

  @override
  State<_SudokuGame> createState() => _SudokuGameState();
}

class _SudokuGameState extends State<_SudokuGame> {
  late final SudokuController _c = SudokuController(widget.puzzle)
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
    winDelay: const Duration(milliseconds: 1500),
    livesStyle: LivesStyle.errors,
    board: SudokuBoardView(controller: _c),
    hintFirst: false,
    showRestart: false,
    actions: () => [
      GameAction(
        icon: Icons.undo_rounded,
        label: 'Annuler',
        onTap: _c.canUndo ? _c.undo : null,
      ),
      GameAction(
        icon: Icons.edit_outlined,
        label: 'Notes',
        active: _c.notesMode,
        onTap: _c.toggleNotes,
      ),
      GameAction(
        icon: Icons.backspace_outlined,
        label: 'Effacer',
        onTap: _c.erase,
      ),
    ],
    bottom: ListenableBuilder(
      listenable: _c,
      builder: (context, _) => Row(
        children: [
          for (var d = 1; d <= _c.size; d++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: _DigitKey(controller: _c, digit: d),
              ),
            ),
        ],
      ),
    ),
  );
}

/// Touche du pavé : le chiffre et le nombre d'exemplaires restant à placer.
/// Une fois les exemplaires tous posés, la touche s'estompe en douceur.
class _DigitKey extends StatelessWidget {
  const _DigitKey({required this.controller, required this.digit});

  final SudokuController controller;
  final int digit;

  static const _fast = Duration(milliseconds: 220);

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final scheme = Theme.of(context).colorScheme;
    final left = c.remaining(digit);
    final done = left == 0;
    final active = c.activeDigit == digit;
    final color = active
        ? scheme.primary
        : c.notesMode
        ? scheme.onSurfaceVariant
        : scheme.onSurface;
    final subColor = active ? scheme.primary : scheme.onSurfaceVariant;
    return Pressable(
      onTap: done || c.isOver ? null : () => c.input(digit),
      semanticLabel: '$digit, encore $left',
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOut,
        opacity: done ? 0.38 : 1,
        child: AnimatedScale(
          duration: const Duration(milliseconds: 380),
          curve: Curves.easeOutCubic,
          scale: done ? 0.92 : 1,
          child: AnimatedContainer(
            duration: _fast,
            height: 66,
            decoration: BoxDecoration(
              color: active && !done
                  ? scheme.primaryContainer
                  : scheme.surfaceContainer,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: active && !done ? scheme.primary : scheme.outlineVariant,
                width: 1.5,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedDefaultTextStyle(
                  duration: _fast,
                  style: TextStyle(
                    fontSize: 28,
                    height: 1.1,
                    fontWeight: FontWeight.w500,
                    color: color,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                  child: Text('$digit'),
                ),
                const SizedBox(height: 2),
                SizedBox(
                  height: 16,
                  child: AnimatedSwitcher(
                    duration: _fast,
                    transitionBuilder: (child, anim) => FadeTransition(
                      opacity: anim,
                      child: ScaleTransition(scale: anim, child: child),
                    ),
                    child: done
                        ? Icon(
                            Icons.check_rounded,
                            key: const ValueKey('done'),
                            size: 15,
                            color: scheme.onSurfaceVariant,
                          )
                        : Text(
                            '$left',
                            key: ValueKey(left),
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.3,
                              color: subColor,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
