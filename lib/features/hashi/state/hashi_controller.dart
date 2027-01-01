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

  @override
  int get fingerprint => gridHash([
    puzzle.width,
    puzzle.height,
    for (final i in puzzle.islands) ...[i.x, i.y, i.n],
    for (final e in puzzle.edges) ...[e.a, e.b],
    ...puzzle.solution,
  ]);

  @override
  Map<String, dynamic> saveState() => {
    'counts': counts.join(),
    'undo': [
      for (final (e, before) in _history) ...[e, before],
    ],
  };

  @override
  void restoreState(Map<String, dynamic> json) {
    final saved = [
      for (final ch in (json['counts'] as String).split('')) int.parse(ch),
    ];
    final flat = (json['undo'] as List).cast<int>();
    final moves = [
      for (var i = 0; i < flat.length; i += 2) (flat[i], flat[i + 1]),
    ];
    if (saved.length != counts.length ||
        saved.any((n) => n > 2) ||
        moves.any((m) => m.$2 < 0 || m.$2 > 2)) {
      throw const FormatException('ponts');
    }
    // Tout annuler doit ramener à la grille vide.
    final check = List.of(saved);
    for (final (e, before) in moves.reversed) {
      check[e] = before;
    }
    if (check.any((n) => n != 0)) throw const FormatException('historique');
    counts.setAll(0, saved);
    _history
      ..clear()
      ..addAll(moves);
  }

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
