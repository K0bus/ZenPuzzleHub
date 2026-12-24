import '../../../core/engine/game_controller.dart';
import '../../../core/feedback/feedback_service.dart';
import '../engine/hashi_engine.dart';

class HashiController extends GameController {
  HashiController(this.puzzle)
    : counts = List.filled(puzzle.edges.length, 0),
      super(maxLives: null);

  final HashiPuzzle puzzle;

  /// Ponts posés (0, 1 ou 2) par arête.
  final List<int> counts;
  final List<(int edge, int before)> _history = [];

  /// Arête refusée (croisement) : l'écran la fait clignoter doucement.
  int? refusedEdge;

  /// Incrémenté à chaque refus, pour relancer l'animation.
  int refusals = 0;

  bool get canUndo => _history.isNotEmpty && !isOver;

  List<int> get degrees => HashiEngine.degrees(puzzle, counts);

  /// Île comblée (exactement son nombre de ponts).
  bool isSatisfied(int island) => degrees[island] == puzzle.islands[island].n;

  /// Île en excès : trop de ponts, signalé en douceur.
  bool isExcess(int island) => degrees[island] > puzzle.islands[island].n;

  /// Les ponts posés forment-ils un seul réseau (pour l'affichage) ?
  bool get networkConnected => HashiEngine.connected(puzzle, counts);

  /// Arêtes voisines possibles de l'île [i] (indices d'îles).
  List<int> neighbours(int i) => [
    for (final e in puzzle.incident[i])
      puzzle.edges[e].a == i ? puzzle.edges[e].b : puzzle.edges[e].a,
  ];

  /// 0 → 1 → 2 → 0 sur l'arête [e].
  void cycle(int e) {
    if (isOver) return;
    final before = counts[e];
    final next = (before + 1) % 3;
    if (next > 0 && puzzle.crossings[e].any((o) => counts[o] > 0)) {
      refusedEdge = e;
      refusals++;
      say('Un pont ne peut pas en croiser un autre.');
      Haptics.tick();
      notifyListeners();
      return;
    }
    refusedEdge = null;
    _history.add((e, before));
    counts[e] = next;
    message = null;
    hint = null;
    if (next == 0) {
      Haptics.tick();
    } else {
      Haptics.tap();
    }
    _afterMove();
    notifyListeners();
  }

  /// Cycle sur le pont entre deux îles voisines ; faux si elles ne le sont pas.
  bool cycleBetween(int a, int b) {
    final e = puzzle.edgeBetween(a, b);
    if (e < 0) return false;
    cycle(e);
    return true;
  }

  void undo() {
    if (!canUndo) return;
    final (e, before) = _history.removeLast();
    counts[e] = before;
    refusedEdge = null;
    message = null;
    hint = null;
    Haptics.tick();
    notifyListeners();
  }

  void _afterMove() {
    final d = degrees;
    var allSatisfied = true;
    for (var i = 0; i < d.length; i++) {
      if (d[i] != puzzle.islands[i].n) {
        allSatisfied = false;
        break;
      }
    }
    if (!allSatisfied) return;
    if (HashiEngine.isSolved(puzzle, counts)) {
      Haptics.success();
      win();
    } else {
      say('Chaque île a son compte, mais le réseau est en plusieurs morceaux.');
    }
  }

  @override
  Hint computeHint() {
    // D'abord un pont posé à tort, puis un pont manquant.
    for (var e = 0; e < counts.length; e++) {
      if (counts[e] > puzzle.solution[e]) {
        final ed = puzzle.edges[e];
        final n = puzzle.solution[e];
        return Hint(
          n == 0
              ? 'Ces deux îles ne doivent pas être reliées.'
              : 'Ces deux îles n’ont besoin que de $n '
                    'pont${n > 1 ? 's' : ''}.',
          [ed.a, ed.b],
        );
      }
    }
    for (var e = 0; e < counts.length; e++) {
      if (counts[e] < puzzle.solution[e]) {
        final ed = puzzle.edges[e];
        final n = puzzle.solution[e];
        return Hint(
          'Entre ces deux îles, il faut $n pont${n > 1 ? 's' : ''}.',
          [ed.a, ed.b],
        );
      }
    }
    return const Hint('Tous les ponts sont en place.');
  }
}
