import '../../../core/engine/game_controller.dart';
import '../../../core/feedback/feedback_service.dart';
import '../engine/nonogram_engine.dart';

enum NonoMark { none, filled, crossed }

class NonogramController extends GameController {
  NonogramController(this.puzzle)
    : marks = List.filled(puzzle.size * puzzle.size, NonoMark.none),
      super(maxLives: null);

  final NonogramPuzzle puzzle;
  final List<NonoMark> marks;

  /// Marque posée par un appui simple : plein, ou croix en mode bascule.
  bool crossMode = false;

  final List<List<(int, NonoMark)>> _history = [];
  List<(int, NonoMark)>? _stroke;
  NonoMark _strokeMark = NonoMark.none;

  int get size => puzzle.size;
  bool get canUndo => _history.isNotEmpty;
  NonoMark get tapMark => crossMode ? NonoMark.crossed : NonoMark.filled;

  @override
  int get fingerprint =>
      gridHash([size, for (final s in puzzle.solution) s ? 1 : 0]);

  @override
  Map<String, dynamic> saveState() {
    // Un trait pas encore terminé n'est pas gardé.
    final kept = List.of(marks);
    for (final (cell, prev) in (_stroke ?? const []).reversed) {
      kept[cell] = prev;
    }
    return {
      'marks': kept.map((m) => m.index).join(),
      'undo': [
        for (final s in _history)
          [
            for (final (cell, prev) in s) ...[cell, prev.index],
          ],
      ],
      // Le mode seul, sans rien de joué, ne mérite pas une sauvegarde.
      if (crossMode && _history.isNotEmpty) 'cross': true,
    };
  }

  @override
  void restoreState(Map<String, dynamic> json) {
    final saved = [
      for (final ch in (json['marks'] as String).split(''))
        NonoMark.values[int.parse(ch)],
    ];
    if (saved.length != marks.length) throw const FormatException('marques');
    final strokes = <List<(int, NonoMark)>>[
      for (final s in json['undo'] as List)
        [
          for (var i = 0; i < (s as List).length; i += 2)
            (s[i] as int, NonoMark.values[s[i + 1] as int]),
        ],
    ];
    // Tout annuler doit ramener à la grille vide.
    final check = List.of(saved);
    for (final s in strokes.reversed) {
      for (final (cell, prev) in s.reversed) {
        check[cell] = prev;
      }
    }
    if (check.any((m) => m != NonoMark.none)) {
      throw const FormatException('historique');
    }
    final cross = json['cross'] as bool? ?? false;
    marks.setAll(0, saved);
    _history
      ..clear()
      ..addAll(strokes);
    crossMode = cross;
  }

  void toggleMode() {
    crossMode = !crossMode;
    Haptics.tick();
    notifyListeners();
  }

  bool _erasing = false;

  /// Débute un trait avec [mark] ; si [first] porte déjà cette marque, le
  /// trait efface au lieu de poser.
  void beginStroke(NonoMark mark, int first) {
    // Un trait encore en cours (lecteur d'écran) se termine ici.
    endStroke();
    if (isOver) return;
    _stroke = [];
    _strokeMark = mark;
    _erasing = marks[first] == mark;
    paint(first);
  }

  /// Applique le trait en cours à [cell] : poser ne remplace que le vide,
  /// effacer ne retire que la marque du trait.
  void paint(int cell) {
    final s = _stroke;
    if (s == null || isOver) return;
    final current = marks[cell];
    if (_erasing ? current != _strokeMark : current != NonoMark.none) return;
    s.add((cell, current));
    marks[cell] = _erasing ? NonoMark.none : _strokeMark;
    hint = null;
    message = null;
    Haptics.tap();
    notifyListeners();
  }

  void endStroke() {
    final s = _stroke;
    _stroke = null;
    if (s == null || s.isEmpty) return;
    _history.add(s);
    _checkWin();
    notifyListeners();
  }

  /// Un appui simple, sans glisser.
  void tap(int cell, {bool cross = false}) {
    beginStroke(cross ? NonoMark.crossed : tapMark, cell);
    endStroke();
  }

  void undo() {
    // Un trait encore en cours (second doigt) se termine ici.
    final s = _stroke;
    _stroke = null;
    if (s != null && s.isNotEmpty) _history.add(s);
    if (isOver || _history.isEmpty) return;
    for (final (cell, prev) in _history.removeLast().reversed) {
      marks[cell] = prev;
    }
    hint = null;
    message = null;
    Haptics.tick();
    notifyListeners();
  }

  List<int> lineCells(int line) => line < size
      ? [for (var c = 0; c < size; c++) line * size + c]
      : [for (var r = 0; r < size; r++) r * size + (line - size)];

  /// Indices que formen les cases pleines de la ligne (`[0]` si aucune).
  List<int> currentClues(int line) => NonogramEngine.cluesOf([
    for (final i in lineCells(line)) marks[i] == NonoMark.filled,
  ]);

  List<int> targetClues(int line) =>
      line < size ? puzzle.rowClues[line] : puzzle.colClues[line - size];

  /// La ligne [line] (lignes `0..n-1`, colonnes `n..2n-1`) est-elle satisfaite ?
  bool lineDone(int line) {
    final a = currentClues(line), b = targetClues(line);
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  void _checkWin() {
    for (var line = 0; line < 2 * size; line++) {
      if (!lineDone(line)) return;
    }
    win();
  }

  @override
  Hint computeHint() {
    final n = size;
    // On ne retient des marques que celles qui sont justes.
    final known = [
      for (var i = 0; i < n * n; i++)
        marks[i] == NonoMark.filled && puzzle.solution[i]
            ? Known.filled
            : marks[i] == NonoMark.crossed && !puzzle.solution[i]
            ? Known.empty
            : Known.unknown,
    ];
    for (var i = 0; i < n * n; i++) {
      final wrong =
          marks[i] == NonoMark.filled && !puzzle.solution[i] ||
          marks[i] == NonoMark.crossed && puzzle.solution[i];
      if (wrong) {
        return Hint('Cette case est marquée à tort.', [i]);
      }
    }
    for (var line = 0; line < 2 * n; line++) {
      final cells = lineCells(line);
      final res = NonogramEngine.solveLine(targetClues(line), [
        for (final i in cells) known[i],
      ]);
      if (res == null) continue;
      final fresh = [
        for (var j = 0; j < n; j++)
          if (res[j] != Known.unknown && known[cells[j]] == Known.unknown)
            cells[j],
      ];
      if (fresh.isEmpty) continue;
      final what = line < n ? 'ligne' : 'colonne';
      final fill = fresh.where((i) => puzzle.solution[i]).toList();
      return Hint(
        fill.isNotEmpty
            ? 'Dans cette $what, ces cases sont forcément pleines.'
            : 'Dans cette $what, ces cases sont forcément vides.',
        fill.isNotEmpty ? fill : fresh,
      );
    }
    return const Hint('Plus de déduction directe : essaie une autre ligne.');
  }
}
