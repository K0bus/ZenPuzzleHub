import '../../../core/engine/game_controller.dart';
import '../../../core/feedback/feedback_service.dart';
import '../engine/pipes_engine.dart';

class PipesController extends GameController {
  PipesController(this.puzzle)
    : masks = puzzle.start,
      taps = List.filled(puzzle.size * puzzle.size, 0),
      super(maxLives: null) {
    _refresh();
  }

  final PipesPuzzle puzzle;
  final List<int> masks;

  /// Quarts de tour faits par le joueur sur chaque tuile, moins ceux qu'il a
  /// annulés (pour l'animation : en hausse, sens horaire ; en baisse, retour).
  final List<int> taps;

  /// Tuiles tournées, dans l'ordre (pour annuler).
  final List<int> history = [];
  Set<int> wet = {};

  int get size => puzzle.size;
  int get moves => history.length;
  bool get canUndo => !isOver && history.isNotEmpty;
  int? get movesLeft =>
      puzzle.maxMoves == null ? null : puzzle.maxMoves! - moves;

  void _refresh() => wet = PipesEngine.flow(size, masks, puzzle.sourceCell);

  /// L'eau sort à l'arrivée ?
  bool _reaches(Set<int> wet, List<int> masks) =>
      wet.contains(puzzle.sinkCell) && masks[puzzle.sinkCell] & Dir.e != 0;

  @override
  int get fingerprint => gridHash([
    size,
    ...puzzle.solved,
    ...puzzle.turns,
    puzzle.sourceRow,
    puzzle.sinkRow,
    ...puzzle.route,
    ...puzzle.checkpoints,
    puzzle.maxMoves ?? -1,
  ]);

  /// La suite des tuiles tournées suffit à retrouver toute la partie.
  @override
  Map<String, dynamic> saveState() => {'turned': List.of(history)};

  @override
  void restoreState(Map<String, dynamic> json) {
    final turned = List<int>.from(json['turned'] as List);
    final max = puzzle.maxMoves;
    if (max != null && turned.length >= max) {
      throw const FormatException('partie déjà finie');
    }
    final grid = puzzle.start;
    for (final cell in turned) {
      if (grid[cell] == _cross) throw const FormatException('coup impossible');
      grid[cell] = Dir.rotate(grid[cell]);
    }
    final flow = PipesEngine.flow(size, grid, puzzle.sourceCell);
    if (_reaches(flow, grid) && puzzle.checkpoints.every(flow.contains)) {
      throw const FormatException('partie déjà finie');
    }
    masks.setAll(0, grid);
    history
      ..clear()
      ..addAll(turned);
    taps.fillRange(0, taps.length, 0);
    for (final cell in turned) {
      taps[cell]++;
    }
    wet = flow;
  }

  /// Ouverte des quatre côtés : la tourner ne change rien.
  static const _cross = 15;

  void rotate(int cell) {
    if (isOver || masks[cell] == _cross) return;
    masks[cell] = Dir.rotate(masks[cell]);
    taps[cell]++;
    history.add(cell);
    hint = null;
    message = null;
    Haptics.tap();
    _refresh();
    final reached = _reaches(wet, masks);
    if (reached && puzzle.checkpoints.every(wet.contains)) {
      win();
    } else if (movesLeft != null && movesLeft! <= 0) {
      mistakes++;
      lose();
    } else if (reached) {
      say(
        'La route est posée : vérifie que chaque étape obligatoire est bien '
        'traversée.',
      );
    }
    notifyListeners();
  }

  /// Tourne la dernière tuile en sens inverse et rend le coup.
  void undo() {
    if (!canUndo) return;
    final cell = history.removeLast();
    masks[cell] = Dir.rotate(masks[cell], 3);
    taps[cell]--;
    hint = null;
    message = null;
    Haptics.tick();
    _refresh();
    notifyListeners();
  }

  @override
  Hint computeHint() {
    final route = puzzle.route;
    for (var k = 0; k < route.length; k++) {
      final cell = route[k];
      final need = _need(k);
      if (masks[cell] & need != need) {
        return Hint(
          puzzle.checkpoints.contains(cell)
              ? 'Cette étape doit être traversée : tourne-la pour que le tuyau '
                    'la rejoigne par les deux côtés.'
              : 'Ce tuyau ne se raccorde pas encore à son voisin. Tourne-le '
                    "jusqu'à ce que l'eau passe.",
          [cell],
        );
      }
    }
    return const Hint("L'eau circule déjà jusqu'au bout.");
  }

  /// Ouvertures indispensables à la k-ième case de la route.
  int _need(int k) {
    final route = puzzle.route;
    final n = size;
    int toward(int a, int b) => b == a - n
        ? Dir.n
        : b == a + n
        ? Dir.s
        : b == a + 1
        ? Dir.e
        : Dir.w;
    var need = 0;
    need |= k == 0 ? Dir.w : toward(route[k], route[k - 1]);
    need |= k == route.length - 1 ? Dir.e : toward(route[k], route[k + 1]);
    return need;
  }
}
