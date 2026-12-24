import '../../../core/engine/game_controller.dart';
import '../../../core/feedback/feedback_service.dart';
import '../engine/slide_engine.dart';

class SlideController extends GameController {
  SlideController(SlidePuzzle puzzle)
    : size = puzzle.size,
      tiles = List.of(puzzle.tiles),
      super(maxLives: null);

  final int size;

  /// `tiles[i]` : numéro de la tuile en case `i` (0 = vide).
  final List<int> tiles;
  int moves = 0;

  /// Anciennes places de la case vide, pour annuler.
  final List<int> _history = [];

  int get blank => tiles.indexOf(0);
  bool get canUndo => _history.isNotEmpty && !isOver;

  /// La tuile en case [index] peut-elle glisser (même ligne ou colonne que le
  /// vide) ?
  bool canSlide(int index) =>
      index != blank &&
      (index ~/ size == blank ~/ size || index % size == blank % size);

  /// Fait glisser la rangée depuis [index]. Renvoie vrai si quelque chose a bougé.
  bool move(int index) {
    if (isOver) return false;
    final from = SlideEngine.slide(tiles, size, index);
    if (from == null) {
      Haptics.tick();
      return false;
    }
    _history.add(from);
    moves++;
    hint = null;
    message = null;
    if (SlideEngine.isSolved(tiles)) {
      win();
    } else {
      Haptics.tap();
    }
    notifyListeners();
    return true;
  }

  void undo() {
    if (!canUndo) return;
    final back = _history.removeLast();
    // Le vide est à l'ancien emplacement du coup : on refait glisser la rangée
    // depuis l'ancienne case vide.
    SlideEngine.slide(tiles, size, back);
    moves--;
    hint = null;
    Haptics.tap();
    notifyListeners();
  }

  @override
  Hint computeHint() {
    final n = size;
    // Remplit d'abord les rangées du haut, de gauche à droite.
    for (var i = 0; i < tiles.length - 1; i++) {
      if (tiles[i] == i + 1) continue;
      final at = tiles.indexOf(i + 1);
      return Hint(
        'Amène la tuile ${i + 1} à sa place : '
        'ligne ${i ~/ n + 1}, colonne ${i % n + 1}.',
        [at, i],
      );
    }
    return const Hint('Il ne manque presque rien : déplace la case vide.');
  }
}
