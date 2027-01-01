import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/seed/prng.dart';
import 'package:zen_puzzle_hub/features/kings/engine/kings_engine.dart';
import 'package:zen_puzzle_hub/features/kings/state/kings_controller.dart';

int r1(KingsPuzzle p) => 1 * p.size + p.solution[1];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late KingsPuzzle p;
  late KingsController c;
  setUp(() {
    p = KingsEngine.generateWith(Prng(9), Difficulty.easy);
    c = KingsController(p);
  });

  test('un appui pose un repère, un second appui le retire', () {
    final cell = p.solution[0];
    c.tap(cell);
    expect(c.marks[cell], KingMark.dot);
    c.tap(cell);
    expect(c.marks[cell], KingMark.none);
  });

  test('le double appui pose le roi, avec ou sans repère', () {
    final king = p.solution[0];
    c.doubleTap(king);
    expect(c.marks[king], KingMark.king);
    final k2 = r1(p);
    c.tap(k2);
    c.doubleTap(k2);
    expect(c.marks[k2], KingMark.king);
  });

  test('un roi valide ne se retire pas', () {
    final king = p.solution[0];
    c.doubleTap(king);
    c.tap(king);
    c.tap(king);
    expect(c.marks[king], KingMark.king);
    expect(c.kings, [king]);
  });

  test('un double appui sur un roi posé est sans effet', () {
    final king = p.solution[0];
    c.doubleTap(king);
    final lives = c.lives;
    c.doubleTap(king);
    expect(c.marks[king], KingMark.king);
    expect(c.lives, lives);
  });

  test('un appui ou double appui sur une case exclue ne fait rien', () {
    final king = p.solution[0];
    c.doubleTap(king);
    final excluded = king == 0 ? 1 : 0; // même ligne que le roi
    c.tap(excluded);
    expect(c.marks[excluded], KingMark.none);
    c.doubleTap(excluded);
    expect(c.marks[excluded], KingMark.none);
    expect(c.lives, c.maxLives);
  });

  test('un roi mal placé laisse un repère retirable et coûte une vie', () {
    final wrong = [
      for (var i = 0; i < p.size * p.size; i++)
        if (!p.isKing(i)) i,
    ].first;
    c.doubleTap(wrong);
    expect(c.marks[wrong], KingMark.dot);
    expect(c.lives, c.maxLives! - 1);
    c.tap(wrong);
    expect(c.marks[wrong], KingMark.none);
  });

  test('un roi pose des ronds automatiques sur les cases exclues', () {
    final n = p.size;
    final king = p.solution[0];
    c.longPress(king);
    for (var i = 0; i < n * n; i++) {
      final sameRow = i ~/ n == 0;
      final sameCol = i % n == king % n;
      final sameRegion = p.regions[i] == p.regions[king];
      final touching = (i ~/ n - 0).abs() <= 1 && (i % n - king % n).abs() <= 1;
      final expected =
          i != king && (sameRow || sameCol || sameRegion || touching);
      expect(c.isAutoDot(i), expected, reason: 'case $i');
    }
  });

  test('glisser pose puis efface des ronds', () {
    c.paintDot(0, add: true);
    c.paintDot(1, add: true);
    expect(c.marks[0], KingMark.dot);
    expect(c.marks[1], KingMark.dot);
    c.paintDot(1, add: false);
    expect(c.marks[1], KingMark.none);
  });

  test('placer tous les rois gagne la partie', () {
    for (var r = 0; r < p.size; r++) {
      c.longPress(r * p.size + p.solution[r]);
    }
    expect(c.isOver, isTrue);
    expect(c.perfect, isTrue);
  });

  test('conflicts liste les rois qui gênent une case', () {
    final king = p.solution[0];
    c.longPress(king);
    // Même colonne, deux lignes plus bas : seul le roi posé gêne.
    expect(c.conflicts(2 * p.size + king), [king]);
    expect(c.conflicts(king), isEmpty);
  });

  /// Cases sans roi de la solution.
  List<int> free() => [
    for (var i = 0; i < p.size * p.size; i++)
      if (!p.isKing(i)) i,
  ];

  test('l’indice signale d’abord un rond posé sur la case d’un roi', () {
    final king = r1(p);
    c.tap(king);
    // Il ne reste qu'une case, fausse, dans cette couleur.
    for (var i = 0; i < p.regions.length; i++) {
      if (p.regions[i] == p.regions[king] && i != king) c.tap(i);
    }
    c.tap(
      [
        for (final i in free())
          if (p.regions[i] == p.regions[king]) i,
      ].first,
    );
    c.showHint();
    expect(c.hint!.cells, [king]);
    expect(c.hint!.message, contains('retire'));
    c.tap(king);
    expect(c.hint, isNull);
  });

  test('annuler retire un trait de glisser en un coup', () {
    c.tap(free().last);
    c.beginStroke();
    for (final i in free().take(3)) {
      c.paintDot(i, add: true);
    }
    c.endStroke();
    c.undo();
    for (final i in free().take(3)) {
      expect(c.marks[i], KingMark.none);
    }
    expect(c.marks[free().last], KingMark.dot);
    c.undo();
    expect(c.canUndo, isFalse);
    expect(c.marks, everyElement(KingMark.none));
  });

  test('annuler ne touche ni aux rois ni aux vies', () {
    final king = p.solution[0];
    final wrong = free().last;
    c.tap(king); // premier appui du double appui
    c.doubleTap(king);
    c.tap(wrong);
    c.doubleTap(wrong);
    expect(c.canUndo, isFalse);
    expect(c.marks[king], KingMark.king);
    expect(c.marks[wrong], KingMark.dot);
    expect(c.lives, c.maxLives! - 1);
  });

  test('une case refusée n’est plus rouge dès qu’on agit dessus', () {
    final wrong = free().first;
    c.longPress(wrong);
    expect(c.errorCell, wrong);
    c.tap(wrong);
    expect(c.errorCell, isNull);
    c.longPress(wrong);
    c.paintDot(wrong, add: false);
    expect(c.errorCell, isNull);
  });
}
