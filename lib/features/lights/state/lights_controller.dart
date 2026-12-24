import '../../../core/engine/game_controller.dart';
import '../../../core/feedback/feedback_service.dart';
import '../engine/lights_engine.dart';

/// Lumières : pas de vies, on peut toujours annuler et reprendre.
class LightsController extends GameController {
  LightsController(this.puzzle)
    : lit = List<bool>.of(puzzle.lit),
      super(maxLives: null);

  final LightsPuzzle puzzle;
  final List<bool> lit;

  /// Historique des touches, pour annuler.
  final List<int> history = [];

  /// Dernière case touchée (origine de la vague de lumière).
  int? lastPressed;

  int get size => puzzle.size;
  int get moves => history.length;
  bool get canUndo => history.isNotEmpty && !isOver;
  int get litCount => lit.where((l) => l).length;

  void _apply(int cell) {
    for (final i in LightsEngine.affected(size, cell)) {
      lit[i] = !lit[i];
    }
    lastPressed = cell;
  }

  void tap(int cell) {
    if (isOver) return;
    _apply(cell);
    history.add(cell);
    hint = null;
    message = null;
    if (litCount == 0) {
      win();
      Haptics.success();
    } else {
      Haptics.tap();
    }
    notifyListeners();
  }

  void undo() {
    if (!canUndo) return;
    final cell = history.removeLast();
    _apply(cell);
    hint = null;
    message = null;
    Haptics.tick();
    notifyListeners();
  }

  /// Étoiles de la partie en cours (affichées à la victoire).
  int get stars => puzzle.stars(moves);

  @override
  Hint computeHint() {
    final solution = LightsEngine.solve(lit, size);
    if (solution == null || solution.isEmpty) {
      return const Hint('Tout est éteint.');
    }
    final cell = solution.first;
    return Hint(
      'Touche cette case : il reste ${solution.length} '
      'coup${solution.length > 1 ? 's' : ''} au mieux.',
      [cell],
    );
  }
}
