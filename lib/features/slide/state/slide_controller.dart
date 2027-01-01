import '../../../core/engine/game_controller.dart';
import '../../../core/feedback/feedback_service.dart';
import '../engine/slide_engine.dart';
import '../engine/slide_solver.dart';

class SlideController extends GameController {
  SlideController(SlidePuzzle puzzle)
    : size = puzzle.size,
      tiles = List.of(puzzle.tiles),
      fingerprint = gridHash([puzzle.size, ...puzzle.tiles]),
      super(maxLives: null);

  final int size;

  @override
  final int fingerprint;

  /// `tiles[i]` : numéro de la tuile en case `i` (0 = vide).
  final List<int> tiles;
  int moves = 0;

  /// Anciennes places de la case vide, pour annuler.
  final List<int> _history = [];

  /// Suite des cases à toucher pour finir, mémorisée au premier indice : tant
  /// que le joueur la suit, les indices déroulent le même plan jusqu'au bout.
  List<int> _plan = const [];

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
    _plan = _plan.isNotEmpty && _plan.first == index
        ? _plan.sublist(1)
        : const [];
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
    _plan = const [];
    hint = null;
    Haptics.tap();
    notifyListeners();
  }

  /// Les places successives de la case vide : toute la partie en découle.
  @override
  Map<String, dynamic> saveState() => {
    'blanks': [..._history, blank],
  };

  @override
  void restoreState(Map<String, dynamic> json) {
    final blanks = List<int>.from(json['blanks'] as List);
    final replay = List.of(tiles);
    if (blanks.isEmpty || blanks.first != blank) throw const FormatException();
    for (final to in blanks.skip(1)) {
      RangeError.checkValidIndex(to, replay);
      if (SlideEngine.slide(replay, size, to) == null ||
          SlideEngine.isSolved(replay)) {
        throw const FormatException();
      }
    }
    tiles.setAll(0, replay);
    _history
      ..clear()
      ..addAll(blanks.take(blanks.length - 1));
    moves = _history.length;
  }

  @override
  Hint computeHint() {
    if (_plan.isEmpty) _plan = SlideSolver.solve(tiles, size) ?? const [];
    if (_plan.isEmpty) {
      return const Hint('Il ne manque presque rien : déplace la case vide.');
    }
    final at = _plan.first, b = blank;
    final count = at ~/ size == b ~/ size
        ? (at - b).abs()
        : (at ~/ size - b ~/ size).abs();
    return Hint(
      count == 1
          ? 'Touche la tuile ${tiles[at]} : elle glisse dans la case vide.'
          : 'Touche la tuile ${tiles[at]} : $count tuiles avancent ensemble.',
      [at],
    );
  }
}
