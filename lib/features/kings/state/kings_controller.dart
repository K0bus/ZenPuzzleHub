import '../../../core/engine/game_controller.dart';
import '../../../core/feedback/feedback_service.dart';
import '../engine/kings_engine.dart';

/// Marques posées par le joueur : un petit rond (« pas de roi ici ») ou un roi.
enum KingMark { none, dot, king }

class KingsController extends GameController {
  KingsController(this.puzzle)
    : marks = List.filled(puzzle.size * puzzle.size, KingMark.none),
      super(maxLives: 4);

  final KingsPuzzle puzzle;
  final List<KingMark> marks;
  int? errorCell;

  /// Historique des ronds : un trait (ou un appui) par entrée, chaque case
  /// codée `case * 2 + (rond avant ? 1 : 0)`. Seules y figurent des cases que
  /// le joueur peut encore modifier : ni roi, ni case exclue par un roi.
  final List<List<int>> _undo = [];

  /// Trait en cours pendant un glisser.
  List<int>? _stroke;

  int get size => puzzle.size;
  bool get canUndo => _undo.isNotEmpty && !isOver;

  Iterable<int> get kings sync* {
    for (var i = 0; i < marks.length; i++) {
      if (marks[i] == KingMark.king) yield i;
    }
  }

  bool _clash(int a, int b) {
    final ar = a ~/ size, ac = a % size, br = b ~/ size, bc = b % size;
    return ar == br ||
        ac == bc ||
        puzzle.regions[a] == puzzle.regions[b] ||
        ((ar - br).abs() <= 1 && (ac - bc).abs() <= 1);
  }

  /// Rois posés qui gênent [cell] (même ligne, colonne, couleur ou contact).
  List<int> conflicts(int cell) => [
    for (final k in kings)
      if (k != cell && _clash(k, cell)) k,
  ];

  /// Case encore possible au vu des rois déjà posés.
  bool isOpen(int cell) =>
      marks[cell] != KingMark.king && kings.every((k) => !_clash(k, cell));

  /// Case exclue par un roi posé : elle reçoit un rond automatique.
  bool isAutoDot(int cell) =>
      marks[cell] != KingMark.king && kings.any((k) => _clash(k, cell));

  /// Rond affiché : posé à la main ou déduit d'un roi.
  bool hasDot(int cell) => marks[cell] == KingMark.dot || isAutoDot(cell);

  /// Un appui simple pose un repère (rond) ou le retire s'il y en a un.
  ///
  /// - Un roi posé n'est jamais retirable : seuls les rois corrects sont
  ///   conservés, un appui dessus ne fait rien.
  /// - Un roi refusé laisse un rond normal (la vie est déjà perdue) : un
  ///   nouvel appui le retire comme n'importe quel repère.
  /// - Une case exclue par un roi (rond automatique) ne se modifie pas.
  void tap(int cell) {
    if (isOver) return;
    switch (marks[cell]) {
      case KingMark.king:
        return;
      case KingMark.none when isAutoDot(cell):
        return;
      case KingMark.none:
        _setDot(cell, true);
      case KingMark.dot:
        _setDot(cell, false);
    }
    Haptics.tap();
    notifyListeners();
  }

  /// Pose ou retire un rond et le note dans l'historique.
  void _setDot(int cell, bool dot) {
    final before = cell * 2 + (marks[cell] == KingMark.dot ? 1 : 0);
    final stroke = _stroke;
    if (stroke == null) {
      _undo.add([before]);
    } else {
      if (stroke.isEmpty) _undo.add(stroke);
      stroke.add(before);
    }
    _mark(cell, dot);
  }

  void _mark(int cell, bool dot) {
    marks[cell] = dot ? KingMark.dot : KingMark.none;
    // Le joueur a repris la main sur la case refusée : elle n'est plus rouge.
    if (errorCell == cell) {
      errorCell = null;
      message = null;
    }
    // L'indice demandait de retirer ce rond.
    final hinted = hint?.cells;
    if (!dot && hinted != null && hinted.length == 1 && hinted.first == cell) {
      hint = null;
    }
  }

  /// Annule le dernier trait de ronds. Ne touche ni aux rois ni aux vies.
  void undo() {
    if (!canUndo) return;
    for (final m in _undo.removeLast()) {
      _mark(m ~/ 2, m.isOdd);
    }
    if (_stroke != null) beginStroke();
    Haptics.tick();
    notifyListeners();
  }

  /// Oublie les cases que le joueur ne peut plus modifier à la main.
  void _forget(bool Function(int cell) gone) {
    for (final entry in _undo) {
      entry.removeWhere((m) => gone(m ~/ 2));
    }
    _undo.removeWhere((entry) => entry.isEmpty);
  }

  /// Double appui : tente de poser un roi, quel que soit l'état du repère.
  ///
  /// Sans effet sur un roi déjà posé, une case exclue par un roi ou une
  /// partie terminée. Si le roi n'est pas à sa place, la case garde un rond
  /// et une vie est perdue (comportement de [longPress]).
  void doubleTap(int cell) => longPress(cell);

  /// Appui long : pose directement un roi (alternative au double appui).
  void longPress(int cell) {
    if (isOver || marks[cell] == KingMark.king || isAutoDot(cell)) return;
    _placeKing(cell);
    notifyListeners();
  }

  /// Début et fin d'un glisser : ses ronds s'annulent ensemble.
  void beginStroke() => _stroke = [];
  void endStroke() => _stroke = null;

  /// Glisser : pose (ou efface) des ronds sur les cases traversées.
  void paintDot(int cell, {required bool add}) {
    if (isOver || marks[cell] == KingMark.king || isAutoDot(cell)) return;
    if ((marks[cell] == KingMark.dot) == add) return;
    _setDot(cell, add);
    Haptics.tap();
    notifyListeners();
  }

  void _placeKing(int cell) {
    if (!puzzle.isKing(cell)) {
      errorCell = cell;
      marks[cell] = KingMark.dot;
      _forget((i) => i == cell);
      Haptics.error();
      loseLife(
        conflicts(cell).isNotEmpty
            ? 'Ces rois se gênent : même ligne, même colonne, même couleur ou '
                  'contact.'
            : 'Ce roi n’a pas sa place ici : il priverait une autre couleur de '
                  'son roi.',
      );
      return;
    }
    Haptics.tap();
    errorCell = null;
    message = null;
    hint = null;
    marks[cell] = KingMark.king;
    _forget((i) => i == cell || isAutoDot(i));
    if (kings.length == size) win();
  }

  @override
  int get fingerprint =>
      gridHash([size, ...puzzle.regions, ...puzzle.solution]);

  @override
  Map<String, dynamic> saveState() => {
    'marks': [for (final m in marks) m.index],
    'undo': [for (final entry in _undo) List.of(entry)],
  };

  @override
  void restoreState(Map<String, dynamic> json) {
    final saved = [
      for (final m in json['marks'] as List) KingMark.values[m as int],
    ];
    final undo = [
      for (final entry in json['undo'] as List) List<int>.from(entry as List),
    ];
    if (saved.length != marks.length) throw const FormatException('rois');
    var placed = 0;
    for (var i = 0; i < saved.length; i++) {
      if (saved[i] != KingMark.king) continue;
      if (!puzzle.isKing(i)) throw const FormatException('rois : roi faux');
      placed++;
    }
    if (placed >= size) throw const FormatException('rois : partie finie');
    for (final entry in undo) {
      if (entry.isEmpty ||
          entry.any(
            (m) =>
                m < 0 ||
                m ~/ 2 >= saved.length ||
                saved[m ~/ 2] == KingMark.king,
          )) {
        throw const FormatException('rois : historique');
      }
    }
    marks.setAll(0, saved);
    _undo
      ..clear()
      ..addAll(undo);
  }

  @override
  Hint computeHint() {
    final n = size;
    // Un rond posé sur la case d'un roi fausserait toutes les déductions.
    for (var i = 0; i < n * n; i++) {
      if (marks[i] == KingMark.dot && puzzle.isKing(i)) {
        return Hint(
          'Ce rond écarte une case dont une couleur a besoin : retire-le.',
          [i],
        );
      }
    }
    final placedRegions = {for (final k in kings) puzzle.regions[k]};
    // Une couleur sans roi qui n'a plus qu'une case possible.
    for (var reg = 0; reg < n; reg++) {
      if (placedRegions.contains(reg)) continue;
      final open = [
        for (var i = 0; i < n * n; i++)
          if (puzzle.regions[i] == reg && isOpen(i) && marks[i] != KingMark.dot)
            i,
      ];
      if (open.length == 1) {
        return Hint(
          "Cette couleur n'a plus qu'une case libre : son roi est forcé.",
          open,
        );
      }
    }
    // Une ligne sans roi qui n'a plus qu'une case possible.
    for (var r = 0; r < n; r++) {
      final row = [for (var c = 0; c < n; c++) r * n + c];
      if (row.any((i) => marks[i] == KingMark.king)) continue;
      final open = row.where(isOpen).toList();
      if (open.length == 1) {
        return Hint(
          "Cette ligne n'a plus qu'une case possible pour son roi.",
          open,
        );
      }
    }
    // Sinon : la plus petite couleur restante.
    var best = <int>[];
    for (var reg = 0; reg < n; reg++) {
      if (placedRegions.contains(reg)) continue;
      final open = [
        for (var i = 0; i < n * n; i++)
          if (puzzle.regions[i] == reg && isOpen(i)) i,
      ];
      if (best.isEmpty || open.length < best.length) best = open;
    }
    return Hint(
      'Pas de déduction directe. Cette couleur n’a que ${best.length} cases '
      'possibles. Lesquelles laissent de la place aux autres ?',
      best,
    );
  }
}
