import '../../../core/engine/game_controller.dart';
import '../../../core/feedback/feedback_service.dart';
import '../../../core/seed/prng.dart';
import '../engine/mahjong_engine.dart';

class MahjongController extends GameController {
  MahjongController(this.puzzle, int seed)
    : faces = [for (final t in puzzle.tiles) t.face],
      present = List.filled(puzzle.tiles.length, true),
      _rng = Prng(seed ^ 0x5bd1e995) {
    _checkMoves();
  }

  final MahjongPuzzle puzzle;

  /// Faces courantes (le mélange les redistribue).
  final List<int> faces;
  final List<bool> present;
  final Prng _rng;
  int? selected;
  bool noMoves = false;

  /// Compte les glissements des tapis (pour l'animation).
  int beltMoves = 0;

  /// Évènements destinés à l'animation : chaque compteur augmente à chaque
  /// occurrence, l'interface compare pour savoir quand jouer l'animation.
  int removeSeq = 0, errorSeq = 0, shuffleSeq = 0;

  /// Dernière paire retirée et dernière tuile bloquée touchée.
  List<int> lastPair = const [];
  int? errorTile;

  /// Tuiles posées sur un tapis roulant, avec leur sens.
  late final Map<int, bool> beltOf = {
    for (final b in puzzle.belts)
      for (final t in b.tiles) t: b.toRight,
  };

  List<TileSlot> get slots => [for (final t in puzzle.tiles) t.slot];
  int get left => present.where((p) => p).length;

  bool isFree(int i) => MahjongEngine.isFree(slots, present, i);

  void tap(int i) {
    if (isOver || !present[i]) return;
    if (!isFree(i)) {
      // Erreur douce : une vibration légère, pas de pénalité.
      Haptics.tick();
      errorTile = i;
      errorSeq++;
      say(
        'Cette tuile est bloquée : elle est couverte, ou serrée des deux '
        'côtés.',
      );
      notifyListeners();
      return;
    }
    final s = selected;
    if (s == null || s == i) {
      selected = s == i ? null : i;
      Haptics.tap();
    } else if (faces[s] == faces[i]) {
      present[s] = false;
      present[i] = false;
      lastPair = [s, i];
      removeSeq++;
      selected = null;
      hint = null;
      message = null;
      Haptics.success();
      if (left == 0) {
        win();
      } else {
        _moveBelts();
        _checkMoves();
        if (noMoves && puzzle.belts.isNotEmpty) {
          // Les tapis ont pu tout bloquer : on redistribue, sans pénalité.
          _redistribute();
          say(
            'Les tapis ont figé le plateau : les tuiles ont été '
            'redistribuées.',
          );
        }
      }
    } else {
      selected = i;
      Haptics.tap();
    }
    notifyListeners();
  }

  List<int>? _freePair() {
    final free = [
      for (var i = 0; i < present.length; i++)
        if (present[i] && isFree(i)) i,
    ];
    for (var a = 0; a < free.length; a++) {
      for (var b = a + 1; b < free.length; b++) {
        if (faces[free[a]] == faces[free[b]]) return [free[a], free[b]];
      }
    }
    return null;
  }

  void _checkMoves() {
    noMoves = _freePair() == null;
    if (noMoves) {
      say('Plus aucune paire libre. Mélange les tuiles restantes.');
    }
  }

  /// Chaque tapis avance d'un cran : les faces de ses tuiles encore en jeu
  /// glissent vers la tuile voisine.
  void _moveBelts() {
    if (puzzle.belts.isEmpty) return;
    var moved = false;
    for (final b in puzzle.belts) {
      final live = [
        for (final t in b.tiles)
          if (present[t]) t,
      ];
      if (live.length < 2) continue;
      final f = [for (final t in live) faces[t]];
      for (var k = 0; k < live.length; k++) {
        faces[live[k]] = b.toRight
            ? f[(k - 1 + f.length) % f.length]
            : f[(k + 1) % f.length];
      }
      if (selected != null && live.contains(selected)) selected = null;
      moved = true;
    }
    if (moved) beltMoves++;
  }

  /// Redistribue les faces restantes de façon à garder une solution.
  /// Coûte une vie.
  void shuffle() {
    if (isOver) return;
    loseLife();
    if (isOver) {
      notifyListeners();
      return;
    }
    _redistribute();
    Haptics.tick();
    notifyListeners();
  }

  void _redistribute() {
    final remaining = [
      for (var i = 0; i < present.length; i++)
        if (present[i]) i,
    ];
    final remainingFaces = [for (final i in remaining) faces[i]]..sort();
    final pairFaces = [
      for (var k = 0; k < remainingFaces.length; k += 2) remainingFaces[k],
    ];
    _rng.shuffle(pairFaces);
    final sub = [for (final i in remaining) slots[i]];
    final assigned = MahjongEngine.assignSolvable(sub, pairFaces, _rng);
    if (assigned != null) {
      for (var k = 0; k < remaining.length; k++) {
        faces[remaining[k]] = assigned[k];
      }
    }
    selected = null;
    message = null;
    shuffleSeq++;
    _checkMoves();
  }

  @override
  Hint computeHint() {
    final pair = _freePair();
    if (pair == null) {
      return const Hint(
        'Plus de paires possibles : mélanger les tuiles coûte '
        'une vie.',
      );
    }
    final high = pair.any((i) => puzzle.tiles[i].slot.z > 0);
    return Hint(
      high
          ? 'Ces deux tuiles sont libres et identiques ; les retirer en dégage '
                'd’autres. Pense à vider d’abord les piles hautes.'
          : 'Ces deux tuiles sont libres et identiques : aucun voisin '
                'au-dessus, un flanc dégagé.',
      pair,
    );
  }
}
