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

  /// Quarts de tour faits par le joueur sur chaque tuile (pour l'animation).
  final List<int> taps;
  int moves = 0;
  Set<int> wet = {};

  int get size => puzzle.size;
  int? get movesLeft =>
      puzzle.maxMoves == null ? null : puzzle.maxMoves! - moves;

  void _refresh() => wet = PipesEngine.flow(size, masks, puzzle.sourceCell);

  void rotate(int cell) {
    if (isOver) return;
    masks[cell] = Dir.rotate(masks[cell]);
    taps[cell]++;
    moves++;
    hint = null;
    message = null;
    Haptics.tap();
    _refresh();
    final reached =
        wet.contains(puzzle.sinkCell) && masks[puzzle.sinkCell] & Dir.e != 0;
    if (reached && puzzle.checkpoints.every(wet.contains)) {
      win();
    } else if (reached) {
      say(
        'La route est posée : vérifie que chaque étape obligatoire est bien '
        'traversée.',
      );
    } else if (movesLeft != null && movesLeft! <= 0) {
      mistakes++;
      lose();
    }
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
