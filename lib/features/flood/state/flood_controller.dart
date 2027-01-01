import '../../../core/engine/game_controller.dart';
import '../../../core/feedback/feedback_service.dart';
import '../engine/flood_engine.dart';

/// Un coup joué : de quoi rejouer l'animation et annuler.
class FloodStep {
  const FloodStep(this.before, this.color);

  /// Grille avant le coup.
  final List<int> before;
  final int color;
}

class FloodController extends GameController {
  FloodController(this.puzzle)
    : cells = List.of(puzzle.cells),
      super(maxLives: null) {
    _recount();
  }

  final FloodPuzzle puzzle;
  final List<int> cells;
  final List<FloodStep> history = [];

  /// Grille avant le dernier changement et distances de l'onde (`null` : pas
  /// d'onde, simple fondu — annulation).
  List<int>? previous;
  List<int>? wave;

  /// Incrémenté à chaque changement de la grille (déclenche l'animation).
  int revision = 0;

  /// Cases de la zone du coin (mise en cache, recalculée à chaque changement).
  Set<int> region = const {};

  /// Taille de la zone du coin.
  int regionSize = 1;

  int get size => puzzle.size;
  int get moves => history.length;
  int get movesLeft => puzzle.budget - moves;
  bool get canUndo => !isOver && history.isNotEmpty;
  int get currentColor => cells[0];

  @override
  int get fingerprint =>
      gridHash([size, puzzle.colors, puzzle.budget, ...puzzle.cells]);

  /// La suite des couleurs jouées suffit : la rejouer redonne la grille et
  /// l'historique d'annulation.
  @override
  Map<String, dynamic> saveState() => {
    'moves': [for (final step in history) step.color],
  };

  @override
  void restoreState(Map<String, dynamic> json) {
    final played = List<int>.from(json['moves'] as List);
    final grid = List<int>.of(puzzle.cells);
    final steps = <FloodStep>[];
    for (final color in played) {
      if (color < 0 || color >= puzzle.colors || color == grid[0]) {
        throw const FormatException('coup impossible');
      }
      steps.add(FloodStep(List<int>.of(grid), color));
      FloodEngine.flood(grid, size, color);
      if (steps.length >= puzzle.budget || FloodEngine.isUniform(grid)) {
        throw const FormatException('partie déjà finie');
      }
    }
    cells.setAll(0, grid);
    history
      ..clear()
      ..addAll(steps);
    _recount();
  }

  void _recount() {
    region = FloodEngine.region(cells, size).toSet();
    regionSize = region.length;
  }

  void play(int color) {
    if (isOver || color == cells[0] || color < 0 || color >= puzzle.colors) {
      return;
    }
    final before = List<int>.of(cells);
    FloodEngine.flood(cells, size, color);
    history.add(FloodStep(before, color));
    previous = before;
    wave = FloodEngine.regionDistances(cells, size);
    revision++;
    hint = null;
    message = null;
    _recount();
    if (FloodEngine.isUniform(cells)) {
      win();
    } else if (movesLeft <= 0) {
      mistakes++;
      lose();
    } else {
      Haptics.tap();
      if (movesLeft <= 3) say('Plus que $movesLeft coups. Prends ton temps.');
    }
    notifyListeners();
  }

  void undo() {
    if (!canUndo) return;
    final step = history.removeLast();
    previous = List<int>.of(cells);
    wave = null;
    cells
      ..clear()
      ..addAll(step.before);
    revision++;
    hint = null;
    message = null;
    _recount();
    Haptics.tick();
    notifyListeners();
  }

  /// Le conseil désigne une couleur de la palette (premier élément de
  /// `cells`), pas une case.
  @override
  Hint computeHint() {
    final next = FloodEngine.solve(cells, size, puzzle.colors);
    if (next.isEmpty) return const Hint('Tout est déjà unifié.');
    return Hint(
      'Cette couleur gagne beaucoup de terrain : elle est entourée.',
      [next.first],
    );
  }
}
