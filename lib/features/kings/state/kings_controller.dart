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

  int get size => puzzle.size;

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
        marks[cell] = KingMark.dot;
        Haptics.tap();
      case KingMark.dot:
        marks[cell] = KingMark.none;
        Haptics.tap();
    }
    notifyListeners();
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

  /// Glisser : pose (ou efface) des ronds sur les cases traversées.
  void paintDot(int cell, {required bool add}) {
    if (isOver || marks[cell] == KingMark.king) return;
    final next = add ? KingMark.dot : KingMark.none;
    if (marks[cell] == next) return;
    marks[cell] = next;
    notifyListeners();
  }

  void _placeKing(int cell) {
    if (!puzzle.isKing(cell)) {
      errorCell = cell;
      marks[cell] = KingMark.dot;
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
    if (kings.length == size) win();
  }

  @override
  Hint computeHint() {
    final n = size;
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
