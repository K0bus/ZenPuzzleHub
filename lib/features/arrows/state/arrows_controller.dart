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

  /// Flèches sorties, dans l'ordre.
  final Set<int> removed = {};

  /// Flèche qui vient d'être bloquée (pour l'animation de refus).
  int? blocked;

  int get size => puzzle.size;
  int get left => puzzle.arrows.length - removed.length;

  Arrow arrow(int id) => puzzle.arrows[id];

  bool isFree(Arrow a) => ArrowsEngine.isClear(size, occupied, a.head, a.dir);

  @override
  int get fingerprint => gridHash([
    size,
    puzzle.relief ? 1 : 0,
    ...puzzle.heights,
    for (final a in puzzle.arrows) ...[a.dir, a.cells.length, ...a.cells],
  ]);

  @override
  Map<String, dynamic> saveState() => {'removed': removed.toList()};

  @override
  void restoreState(Map<String, dynamic> json) {
    final out = List<int>.from(json['removed'] as List);
    if (out.length >= puzzle.arrows.length) {
      throw const FormatException('partie déjà finie');
    }
    // On rejoue les sorties : chacune devait avoir la voie libre.
    final grid = List<int>.of(occupied);
    for (final id in out) {
      final a = puzzle.arrows[id];
      if (grid[a.head] != id ||
          !ArrowsEngine.isClear(size, grid, a.head, a.dir)) {
        throw const FormatException('sortie impossible');
      }
      for (final c in a.cells) {
        grid[c] = -1;
      }
    }
    occupied.setAll(0, grid);
    removed
      ..clear()
      ..addAll(out);
  }

  /// Renvoie vrai si la flèche est sortie.
  bool tapCell(int cell) {
    if (isOver) return false;
    final id = occupied[cell];
    if (id == -1) return false;
    final a = arrow(id);
    if (!isFree(a)) {
      blocked = id;
      loseLife('Une autre flèche bloque celle-ci. Libère d’abord sa route.');
      // À la dernière vie, l'écran de jeu vibre déjà pour la défaite.
      if (!isOver) Haptics.error();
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
