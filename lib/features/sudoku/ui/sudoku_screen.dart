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
  late final SudokuController _c = SudokuController(widget.puzzle);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GameScaffold(
    session: widget.session,
    controller: _c,
    livesStyle: LivesStyle.errors,
    board: SudokuBoardView(controller: _c),
    hintFirst: false,
    showRestart: false,
    actions: () => [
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
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: _DigitKey(controller: _c, digit: d),
              ),
            ),
        ],
      ),
    ),
  );
}

/// Touche du pavé : le chiffre et le nombre d'exemplaires restant à placer.
class _DigitKey extends StatelessWidget {
  const _DigitKey({required this.controller, required this.digit});

  final SudokuController controller;
  final int digit;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final scheme = Theme.of(context).colorScheme;
    final left = c.remaining(digit);
    final done = left == 0;
    final active = c.activeDigit == digit;
    final color = done
        ? scheme.outline
        : active
        ? scheme.primary
        : c.notesMode
        ? scheme.onSurfaceVariant
        : scheme.onSurface;
    return Pressable(
      onTap: done || c.isOver ? null : () => c.input(digit),
      semanticLabel: '$digit, encore $left',
      child: AspectRatio(
        aspectRatio: 0.62,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            color: active ? scheme.primaryContainer : scheme.surfaceContainer,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: active ? scheme.primary : scheme.outlineVariant,
              width: 1.5,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FittedBox(
                child: Text(
                  '$digit',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w500,
                    color: color,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              done
                  ? Icon(Icons.check_rounded, size: 14, color: color)
                  : Text(
                      '$left',
                      style: TextStyle(
                        fontSize: 12,
                        color: active
                            ? scheme.primary
                            : scheme.onSurfaceVariant,
                      ),
                    ),
            ],
          ),
        ),
      ),
    );
  }
}
