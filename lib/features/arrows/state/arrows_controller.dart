import '../../../core/engine/game_controller.dart';
import '../../../core/feedback/feedback_service.dart';
import '../engine/arrows_engine.dart';

class ArrowsController extends GameController {
  ArrowsController(this.puzzle)
    : occupied = List.filled(puzzle.size * puzzle.size, -1),
      super(maxLives: 5) {
    for (final a in puzzle.arrows) {
      for (final c in a.cells) {
        occupied[c] = a.id;
      }
    }
  }

  final ArrowsPuzzle puzzle;

  /// Flèche présente sur chaque case (-1 : vide).
  final List<int> occupied;
  final Set<int> removed = {};

  /// Flèche qui vient d'être bloquée (pour l'animation de refus).
  int? blocked;

  int get size => puzzle.size;
  int get left => puzzle.arrows.length - removed.length;

  Arrow arrow(int id) => puzzle.arrows[id];

  bool isFree(Arrow a) => ArrowsEngine.isClear(size, occupied, a.head, a.dir);

  /// Renvoie vrai si la flèche est sortie.
  bool tapCell(int cell) {
    if (isOver) return false;
    final id = occupied[cell];
    if (id == -1) return false;
    final a = arrow(id);
    if (!isFree(a)) {
      blocked = id;
      Haptics.error();
      loseLife('Une autre flèche bloque celle-ci. Libère d’abord sa route.');
      notifyListeners();
      return false;
    }
    Haptics.tap();
    for (final c in a.cells) {
      occupied[c] = -1;
    }
    removed.add(id);
    blocked = null;
    hint = null;
    message = null;
    if (left == 0) win();
    notifyListeners();
    return true;
  }

  @override
  Hint computeHint() {
    Arrow? fallback;
    for (final a in puzzle.arrows) {
      if (removed.contains(a.id) || !isFree(a)) continue;
      fallback ??= a;
      // Une flèche libre qui en bloquait une autre ?
      final unblocks = puzzle.arrows.any(
        (b) =>
            !removed.contains(b.id) &&
            b.id != a.id &&
            ArrowsEngine.blocker(size, occupied, b.head, b.dir) == a.id,
      );
      if (unblocks) {
        return Hint(
          'Cette flèche a la voie libre devant sa pointe, et la retirer en '
          'débloque d’autres.',
          a.cells,
        );
      }
    }
    return Hint(
      "Cette flèche a la voie libre : rien devant sa pointe jusqu'à la "
      'sortie. Elle peut glisser dehors.',
      fallback?.cells ?? const [],
    );
  }
}
