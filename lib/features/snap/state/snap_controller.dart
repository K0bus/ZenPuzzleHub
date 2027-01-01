import 'package:flutter/foundation.dart';

import '../../../core/engine/game_controller.dart';
import '../../../core/feedback/feedback_service.dart';
import '../engine/snap_engine.dart';

class SnapController extends GameController {
  SnapController(this.puzzle) : super(maxLives: 5);

  final SnapPuzzle puzzle;

  /// Trait du joueur, depuis la case du 1.
  final List<int> trail = [];

  /// Trait au début du geste en cours (`null` : pas de geste).
  List<int>? _before;

  /// Dernier morceau effacé en repassant sur le trait : Annuler le rend, car
  /// le doigt croise parfois le trait sans le vouloir.
  List<int> _cut = const [];

  void _truncate(int at) {
    if (at + 1 == trail.length) return;
    // Un simple pas en arrière est voulu : rien à rendre.
    _cut = trail.length - at > 2 ? trail.sublist(at + 1) : const [];
    trail.removeRange(at + 1, trail.length);
  }

  int get size => puzzle.size;

  @override
  int get fingerprint => gridHash([
    size,
    ...puzzle.path,
    for (final MapEntry(key: cell, value: number)
        in puzzle.numbers.entries) ...[cell, number],
  ]);

  @override
  Map<String, dynamic> saveState() => {'trail': List.of(trail)};

  @override
  void restoreState(Map<String, dynamic> json) {
    final saved = List<int>.from(json['trail'] as List);
    var number = 0;
    for (var k = 0; k < saved.length; k++) {
      final cell = saved[k];
      final v = puzzle.numbers[cell];
      final ok =
          cell >= 0 &&
          cell < size * size &&
          saved.indexOf(cell) == k &&
          (k == 0
              ? v == 1
              : SnapEngine.adjacent(size, saved[k - 1], cell) &&
                    (v == null || v == number + 1));
      if (!ok) throw const FormatException('trait impossible');
      number = v ?? number;
    }
    if (saved.length == size * size) {
      throw const FormatException('partie déjà finie');
    }
    trail
      ..clear()
      ..addAll(saved);
  }

  int get _lastNumber {
    for (var k = trail.length - 1; k >= 0; k--) {
      final v = puzzle.numbers[trail[k]];
      if (v != null) return v;
    }
    return 0;
  }

  bool _canEnter(int cell) {
    if (trail.contains(cell)) return false;
    if (!SnapEngine.adjacent(size, trail.last, cell)) return false;
    final v = puzzle.numbers[cell];
    return v == null || v == _lastNumber + 1;
  }

  /// Un appui sur [cell] a-t-il un effet : reprendre le trait à cette case, le
  /// commencer, ou l'avancer d'un pas ?
  bool canTouch(int cell) =>
      trail.contains(cell) ||
      puzzle.numbers[cell] == 1 ||
      trail.isNotEmpty && _canEnter(cell);

  /// Équivalent d'un glissé d'une seule case, pour jouer sans tracer.
  void touch(int cell) {
    if (trail.contains(cell) || puzzle.numbers[cell] == 1) {
      start(cell);
    } else {
      moveTo(cell);
    }
    end();
  }

  /// Début d'un geste : sur le 1 on repart de zéro, sur le trait on reprend
  /// depuis cette case.
  void start(int cell) {
    if (isOver) return;
    _before = List.of(trail);
    final at = trail.indexOf(cell);
    if (at >= 0) {
      _truncate(at);
    } else if (puzzle.numbers[cell] == 1) {
      trail
        ..clear()
        ..add(cell);
    } else {
      return;
    }
    hint = null;
    message = null;
    notifyListeners();
  }

  /// Le doigt passe sur [cell] : le trait avance, ou recule jusqu'à cette
  /// case s'il y passe déjà.
  void moveTo(int cell) {
    if (isOver || trail.isEmpty || trail.last == cell) return;
    final at = trail.indexOf(cell);
    if (at < 0 && !_canEnter(cell)) return;
    _before ??= List.of(trail);
    hint = null;
    message = null;
    if (at >= 0) {
      _truncate(at);
      Haptics.tick();
      notifyListeners();
      return;
    }
    trail.add(cell);
    _cut = const [];
    Haptics.tap();
    if (trail.length == size * size && _lastNumber == puzzle.lastNumber) {
      win();
    }
    notifyListeners();
  }

  bool get canUndo => !isOver && (_cut.isNotEmpty || trail.length > 1);

  /// Rend le morceau tout juste effacé, sinon retire la dernière case.
  void undo() {
    if (!canUndo) return;
    if (_cut.isNotEmpty) {
      trail.addAll(_cut);
      _cut = const [];
    } else {
      trail.removeLast();
    }
    hint = null;
    message = null;
    Haptics.tap();
    notifyListeners();
  }

  /// Fin du geste : si le trait a bougé et n'a plus aucune issue, c'est une
  /// erreur.
  void end() {
    final before = _before;
    _before = null;
    if (isOver || trail.isEmpty || trail.length == size * size) return;
    if (before == null || listEquals(before, trail)) return;
    final head = trail.last;
    final stuck = SnapEngine.neighbors(size, head).every((x) => !_canEnter(x));
    if (stuck) {
      loseLife(
        'Le trait est coincé ici. Reviens en arrière en glissant sur '
        'ton tracé.',
      );
      // À la dernière vie, l'écran de jeu vibre déjà pour la défaite.
      if (!isOver) Haptics.error();
      notifyListeners();
    }
  }

  @override
  Hint computeHint() {
    final plan = puzzle.path;
    for (var k = 0; k < trail.length; k++) {
      if (trail[k] != plan[k]) {
        return Hint(
          "Ton trait s'écarte du tracé prévu à partir de cette case. "
          'Reviens-y et essaie une autre direction.',
          [plan[k - 1 < 0 ? 0 : k - 1]],
        );
      }
    }
    final next = plan[trail.length.clamp(0, plan.length - 1)];
    return Hint(
      trail.isEmpty
          ? 'Pose ton doigt sur le 1 et glisse vers les cases voisines.'
          : 'Le trait doit continuer par cette case pour ne laisser aucune '
                'case isolée derrière lui.',
      [next],
    );
  }
}
