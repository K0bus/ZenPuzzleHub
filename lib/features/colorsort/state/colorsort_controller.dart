import '../../../core/engine/game_controller.dart';
import '../../../core/feedback/feedback_service.dart';
import '../engine/colorsort_engine.dart';

class ColorSortController extends GameController {
  ColorSortController(this.puzzle)
    : tubes = [for (final t in puzzle.tubes) List.of(t)],
      super(maxLives: null);

  final ColorSortPuzzle puzzle;
  final List<List<int>> tubes;
  final List<Pour> _history = [];

  int get capacity => puzzle.capacity;
  int get moves => _history.length;
  bool get canUndo => _history.isNotEmpty && !isOver;

  /// Tube soulevé, en attente de sa destination.
  int? selected;

  /// Dernier versement, et son numéro (l'écran s'en sert pour l'animer).
  Pour? lastPour;
  int pourSerial = 0;

  /// Dernier coup annulé (pour animer le retour).
  bool lastWasUndo = false;

  /// Tube supplémentaire offert, une seule fois.
  bool extraUsed = false;

  @override
  int get fingerprint => gridHash([
    capacity,
    for (final t in puzzle.tubes) ...[t.length, ...t],
  ]);

  /// Les versements suffisent : rejoués depuis la grille de départ, ils
  /// redonnent les tubes et l'historique d'annulation.
  @override
  Map<String, dynamic> saveState() => {
    'extra': extraUsed,
    'pours': [
      for (final p in _history) ...[p.from, p.to],
    ],
  };

  @override
  void restoreState(Map<String, dynamic> json) {
    final extra = json['extra'] as bool;
    final flat = List<int>.from(json['pours'] as List);
    if (flat.length.isOdd) throw const FormatException('tubes : versements');
    final next = [for (final t in puzzle.tubes) List.of(t), if (extra) <int>[]];
    final history = <Pour>[];
    for (var k = 0; k < flat.length; k += 2) {
      final p = ColorSortEngine.pour(next, capacity, flat[k], flat[k + 1]);
      if (p == null) throw const FormatException('tubes : versement');
      history.add(p);
    }
    if (ColorSortEngine.isSolved(next, capacity)) {
      throw const FormatException('tubes : partie finie');
    }
    tubes
      ..clear()
      ..addAll(next);
    _history
      ..clear()
      ..addAll(history);
    extraUsed = extra;
  }

  void tap(int i) {
    if (isOver) return;
    hint = null;
    message = null;
    final from = selected;
    if (from == null) {
      if (tubes[i].isEmpty) {
        Haptics.tick();
        say('Ce tube est vide : choisis-en un qui contient du liquide.');
      } else {
        selected = i;
        Haptics.tap();
      }
      notifyListeners();
      return;
    }
    if (from == i) {
      selected = null;
      Haptics.tap();
      notifyListeners();
      return;
    }
    final p = ColorSortEngine.pour(tubes, capacity, from, i);
    if (p == null) {
      // Versement impossible : ce tube (forcément non vide) devient la
      // nouvelle source, sans erreur, et on enchaîne.
      selected = i;
      Haptics.tap();
      notifyListeners();
      return;
    }
    _history.add(p);
    selected = null;
    lastPour = p;
    lastWasUndo = false;
    pourSerial++;
    if (ColorSortEngine.isSolved(tubes, capacity)) {
      // La fin de partie a sa propre vibration (GameScaffold).
      win();
    } else if (ColorSortEngine.isDone(tubes[i], capacity)) {
      Haptics.success();
    } else {
      Haptics.tick();
    }
    notifyListeners();
  }

  void undo() {
    if (!canUndo) return;
    final p = _history.removeLast();
    ColorSortEngine.undo(tubes, p);
    selected = null;
    lastPour = p;
    lastWasUndo = true;
    pourSerial++;
    hint = null;
    message = null;
    Haptics.tap();
    notifyListeners();
  }

  /// Ajoute un tube vide, une seule fois par partie.
  void addTube() {
    if (isOver || extraUsed) return;
    extraUsed = true;
    tubes.add(<int>[]);
    selected = null;
    hint = null;
    message = null;
    Haptics.tap();
    notifyListeners();
  }

  @override
  Hint computeHint() {
    final plan = ColorSortEngine.solve(tubes, capacity, maxNodes: 15000);
    if (plan == null || plan.isEmpty) {
      return const Hint(
        'Plus de chemin évident depuis ici. Annule quelques coups, ou '
        'ajoute un tube.',
      );
    }
    final m = plan.first;
    return Hint('Verse ce tube dans celui-ci : les couleurs se rassemblent.', [
      m.from,
      m.to,
    ]);
  }
}
