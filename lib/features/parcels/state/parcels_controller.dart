import '../../../core/engine/game_controller.dart';
import '../../../core/feedback/feedback_service.dart';
import '../engine/parcels_engine.dart';

/// Un coup annulable : la parcelle posée (ou rien) et celles retirées.
typedef _Move = ({Parcel? added, List<Parcel> removed});

class ParcelsController extends GameController {
  ParcelsController(this.puzzle) : super(maxLives: null);

  final ParcelsPuzzle puzzle;

  final List<Parcel> _placed = [];
  final List<_Move> _history = [];

  /// Parcelles posées, qui ne se chevauchent jamais.
  List<Parcel> get placed => List.unmodifiable(_placed);

  /// Parcelle en cours de tracé, et la case d'où part le doigt.
  Parcel? get draft => _draft;
  Parcel? _draft;
  int? get draftFrom => _from;
  int? _from;

  /// Premier coin choisi d'une touche ; une seconde touche ferme la parcelle.
  /// Permet de jouer sans glisser (lecteur d'écran compris).
  int? get corner => _corner;
  int? _corner;

  int get size => puzzle.size;
  bool get canUndo => _history.isNotEmpty && !isOver;

  /// Parcelles qui contiennent un seul nombre, égal à leur surface.
  int get fitting => _placed.where(puzzle.fits).length;

  Parcel? parcelAt(int cell) {
    for (final p in _placed) {
      if (p.containsCell(cell, size)) return p;
    }
    return null;
  }

  @override
  int get fingerprint => gridHash([
    size,
    ...puzzle.clues,
    for (final p in puzzle.solution) _encode(p),
  ]);

  /// Une parcelle tient dans un entier : ses deux coins.
  int _encode(Parcel p) =>
      (p.top * size + p.left) * size * size + p.bottom * size + p.right;

  Parcel _decode(Object? value) {
    final code = value as int, cells = size * size;
    if (code < 0 || code >= cells * cells) {
      throw const FormatException('parcelle');
    }
    final p = Parcel.between(code ~/ cells, code % cells, size);
    if (_encode(p) != code || p.area < 2) {
      throw const FormatException('coins');
    }
    return p;
  }

  @override
  Map<String, dynamic> saveState() => {
    // Un tracé pas encore terminé n'est pas gardé.
    'placed': [for (final p in _placed) _encode(p)],
    'undo': [
      for (final m in _history)
        [
          if (m.added == null) -1 else _encode(m.added!),
          for (final p in m.removed) _encode(p),
        ],
    ],
  };

  @override
  void restoreState(Map<String, dynamic> json) {
    final saved = [for (final v in json['placed'] as List) _decode(v)];
    final moves = <_Move>[
      for (final m in json['undo'] as List)
        (
          added: (m as List).first == -1 ? null : _decode(m.first),
          removed: [for (final v in m.skip(1)) _decode(v)],
        ),
    ];
    _checkApart(saved);
    if (_isComplete(saved)) throw const FormatException('déjà fini');
    // Tout annuler doit ramener au jardin vide.
    final check = List.of(saved);
    for (final m in moves.reversed) {
      if (m.added != null && !check.remove(m.added)) {
        throw const FormatException('historique');
      }
      check.addAll(m.removed);
      _checkApart(check);
    }
    if (check.isNotEmpty) throw const FormatException('historique');
    _placed
      ..clear()
      ..addAll(saved);
    _history
      ..clear()
      ..addAll(moves);
  }

  static void _checkApart(List<Parcel> list) {
    for (var i = 0; i < list.length; i++) {
      for (var j = 0; j < i; j++) {
        if (list[i].overlaps(list[j])) {
          throw const FormatException('chevauchement');
        }
      }
    }
  }

  void _clearNotes() {
    message = null;
    hint = null;
  }

  /// Début d'un tracé. L'indice affiché reste visible jusqu'à la pose.
  void dragStart(int cell) {
    if (isOver) return;
    _corner = null;
    _from = cell;
    _draft = Parcel.between(cell, cell, size);
    Haptics.tap();
    notifyListeners();
  }

  void dragOver(int cell) {
    if (isOver || _from == null) return;
    final next = Parcel.between(_from!, cell, size);
    if (next == _draft) return;
    _draft = next;
    puzzle.fits(next) ? Haptics.tick() : Haptics.tap();
    notifyListeners();
  }

  /// Fin du tracé : pose la parcelle. Un tracé d'une seule case est oublié.
  void dragEnd() {
    final p = _draft;
    if (p == null) return;
    _dropDraft();
    if (!isOver && p.area > 1) _place(p);
    notifyListeners();
  }

  void dragCancel() {
    if (_draft == null) return;
    _dropDraft();
    notifyListeners();
  }

  void _dropDraft() {
    _draft = null;
    _from = null;
  }

  /// Touche : enlève la parcelle touchée ; sur une case libre, choisit un
  /// coin, puis le coin opposé.
  void tap(int cell) {
    if (isOver || _draft != null) return;
    final p = parcelAt(cell);
    if (p != null) {
      _corner = null;
      _apply((added: null, removed: [p]));
      _clearNotes();
      Haptics.tap();
    } else if (_corner == null) {
      _corner = cell;
      Haptics.tap();
    } else {
      final from = _corner!;
      _corner = null;
      if (from == cell) {
        Haptics.tap();
      } else {
        _place(Parcel.between(from, cell, size));
      }
    }
    notifyListeners();
  }

  /// Pose [p] à la place des parcelles qu'elle chevauche.
  void _place(Parcel p) {
    _clearNotes();
    if (_placed.contains(p)) return;
    _apply((
      added: p,
      removed: [
        for (final q in _placed)
          if (q.overlaps(p)) q,
      ],
    ));
    puzzle.fits(p) ? Haptics.tick() : Haptics.tap();
    if (_isComplete(_placed)) win();
  }

  void _apply(_Move move) {
    _placed.removeWhere(move.removed.contains);
    if (move.added != null) _placed.add(move.added!);
    _history.add(move);
  }

  bool _isComplete(List<Parcel> list) =>
      list.length == puzzle.solution.length && list.every(puzzle.fits);

  void undo() {
    // Un tracé encore en cours (second doigt) est abandonné.
    _dropDraft();
    _corner = null;
    if (canUndo) {
      final move = _history.removeLast();
      _placed
        ..remove(move.added)
        ..addAll(move.removed);
      _clearNotes();
      Haptics.tick();
    }
    notifyListeners();
  }

  @override
  Hint computeHint() {
    for (final p in _placed) {
      if (puzzle.solution.contains(p)) continue;
      final numbers = p.cells(size).where((i) => puzzle.clues[i] != 0).length;
      return Hint(switch (numbers) {
        0 => 'Cette parcelle ne contient aucun nombre.',
        1 when puzzle.fits(p) =>
          'Cette parcelle a la bonne taille, mais elle se place autrement.',
        1 => 'Cette parcelle n’a pas la surface de son nombre.',
        _ => 'Cette parcelle contient plusieurs nombres.',
      }, p.cells(size));
    }
    // Tout ce qui est posé est juste : on cherche le nombre le plus contraint.
    final open = ParcelsEngine.openPlaces(puzzle, _placed);
    int? pick;
    for (final cell in open.keys) {
      if (pick == null || open[cell]!.length < open[pick]!.length) pick = cell;
    }
    if (pick == null) return const Hint('Tout est en place.');
    final cell = pick, value = puzzle.clues[cell];
    final place = puzzle.solution.firstWhere((p) => p.containsCell(cell, size));
    return Hint(
      open[cell]!.length == 1
          ? 'Ce $value n’a plus qu’une seule place possible.'
          : 'La parcelle de ce $value se trouve ici.',
      place.cells(size),
    );
  }
}
