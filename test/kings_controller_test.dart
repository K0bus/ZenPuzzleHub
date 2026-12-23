import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/seed/prng.dart';
import 'package:zen_puzzle_hub/features/kings/engine/kings_engine.dart';
import 'package:zen_puzzle_hub/features/kings/state/kings_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late KingsPuzzle p;
  late KingsController c;
  setUp(() {
    p = KingsEngine.generateWith(Prng(9), Difficulty.easy);
    c = KingsController(p);
  });

  test('un appui pose un rond, un second appui pose le roi', () {
    final king = p.solution[0]; // ligne 0
    c.tap(king);
    expect(c.marks[king], KingMark.dot);
    c.tap(king);
    expect(c.marks[king], KingMark.king);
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
    // Retirer le roi efface les ronds automatiques.
    c.tap(king);
    expect(List.generate(n * n, c.isAutoDot).any((d) => d), isFalse);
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
}
