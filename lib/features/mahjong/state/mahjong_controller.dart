import '../../../core/engine/game_controller.dart';
import '../../../core/feedback/feedback_service.dart';
import '../../../core/seed/prng.dart';
import '../engine/mahjong_engine.dart';

class MahjongController extends GameController {
  MahjongController(this.puzzle, int seed)
    : faces = [for (final t in puzzle.tiles) t.face],
      present = List.filled(puzzle.tiles.length, true),
      _seed = seed ^ 0x5bd1e995 {
    _checkMoves();
  }

  final MahjongPuzzle puzzle;

  /// Faces courantes (le mélange les redistribue).
  final List<int> faces;
  final List<bool> present;
  final int _seed;

  /// Nombre de redistributions. Chacune a son propre tirage, déduit de la
  /// graine et de ce rang : il suffit de le sauver pour reprendre à
  /// l'identique.
  int _deals = 0;
  int? selected;
  bool noMoves = false;

  /// Vrai quand moins de deux tuiles sont libres (les dernières sont
  /// empilées) : aucun mélange n'y changerait rien, alors toutes les tuiles
  /// restantes deviennent libres. La partie peut ainsi toujours se finir.
  bool released = false;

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

  late final List<TileSlot> slots = [for (final t in puzzle.tiles) t.slot];
  int get left => present.where((p) => p).length;

  bool isFree(int i) => released || MahjongEngine.isFree(slots, present, i);

  @override
  int get fingerprint => gridHash([
    for (final t in puzzle.tiles) ...[t.slot.x, t.slot.y, t.slot.z, t.face],
    for (final b in puzzle.belts) ...[b.toRight ? 1 : 0, ...b.tiles],
  ]);

  @override
  Map<String, dynamic> saveState() => {
    // Les tapis et les mélanges déplacent les faces : on les garde telles
    // quelles, avec les tuiles encore en jeu.
    'faces': List.of(faces),
    'present': [for (final p in present) p ? 1 : 0],
    'deals': _deals,
  };

  @override
  void restoreState(Map<String, dynamic> json) {
    final savedFaces = List<int>.from(json['faces'] as List);
    final savedPresent = [
      for (final p in List<int>.from(json['present'] as List)) p == 1,
    ];
    final deals = json['deals'] as int;
    final n = faces.length;
    if (savedFaces.length != n || savedPresent.length != n || deals < 0) {
      throw const FormatException('mahjong : taille');
    }
    // Les faces ne font que changer de place.
    final a = List.of(savedFaces)..sort();
    final b = [for (final t in puzzle.tiles) t.face]..sort();
    final alone = <int>{};
    for (var i = 0; i < n; i++) {
      if (a[i] != b[i]) throw const FormatException('mahjong : faces');
      if (!savedPresent[i]) continue;
      if (!alone.remove(savedFaces[i])) alone.add(savedFaces[i]);
    }
    if (alone.isNotEmpty || !savedPresent.contains(true)) {
      throw const FormatException('mahjong : paires');
    }
    faces.setAll(0, savedFaces);
    present.setAll(0, savedPresent);
    _deals = deals;
    _checkMoves();
  }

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
      if (left == 0) {
        // La fin de partie a sa propre vibration (GameScaffold).
        win();
      } else {
        Haptics.success();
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
    released = MahjongEngine.freeTiles(slots, present).length < 2;
    if (released) {
      say(
        'Ces tuiles se bloquent entre elles : elles sont toutes libérées. '
        'Touche deux fois une pile.',
      );
    }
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
  /// Coûte une vie, sauf si mélanger ne changerait rien.
  void shuffle() {
    if (isOver) return;
    final faceLeft = {
      for (var i = 0; i < present.length; i++)
        if (present[i]) faces[i],
    };
    if (faceLeft.length < 2) {
      Haptics.tick();
      say('Les tuiles restantes sont toutes identiques : rien à mélanger.');
      notifyListeners();
      return;
    }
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
    final rng = Prng(mixSeed(_seed + _deals++));
    rng.shuffle(pairFaces);
    final sub = [for (final i in remaining) slots[i]];
    // Si aucune répartition ne suit les règles (pile isolée), on en prend une
    // qui compte sur la libération des dernières tuiles : il y en a toujours.
    final assigned =
        MahjongEngine.assignSolvable(sub, pairFaces, rng) ??
        MahjongEngine.assignSolvable(sub, pairFaces, rng, release: true)!;
    for (var k = 0; k < remaining.length; k++) {
      faces[remaining[k]] = assigned[k];
    }
    selected = null;
    hint = null;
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
    if (released) {
      return Hint(
        'Les tuiles restantes sont toutes libres, même recouvertes : retire '
        'cette paire.',
        pair,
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
