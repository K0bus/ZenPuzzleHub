import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/engine/game_controller.dart';
import 'package:zen_puzzle_hub/features/snap/engine/snap_engine.dart';
import 'package:zen_puzzle_hub/features/snap/state/snap_controller.dart';

/// Serpentin 3 × 3 : 0 1 2 / 5 4 3 / 6 7 8.
const _puzzle = SnapPuzzle(
  size: 3,
  path: [0, 1, 2, 5, 4, 3, 6, 7, 8],
  numbers: {0: 1, 4: 2, 8: 3},
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final haptics = <String>[];

  setUp(() {
    haptics.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            haptics.add(call.arguments as String);
          }
          return null;
        });
  });

  /// Un geste complet passant par [cells].
  void drag(SnapController c, List<int> cells) {
    c.start(cells.first);
    cells.skip(1).forEach(c.moveTo);
    c.end();
  }

  test('le tracé prévu gagne sans erreur', () {
    final c = SnapController(_puzzle);
    drag(c, _puzzle.path);
    expect(c.status, GameStatus.won);
    expect(c.perfect, isTrue);
  });

  test('un trait coincé coûte une vie, une seule fois par trait', () {
    final c = SnapController(_puzzle);
    drag(c, [0, 1, 4, 3]);
    expect(c.lives, 5); // 6 est libre
    drag(c, [3, 6, 7]);
    expect(c.lives, 5); // 8 (numéro 3) est libre
    drag(c, [7, 8]);
    expect(c.lives, 5); // 5 est libre
    drag(c, [8, 5, 2]);
    expect(c.status, GameStatus.won);

    final d = SnapController(_puzzle);
    // Arrivé en 1, tout est déjà pris autour : cul-de-sac.
    drag(d, [0, 3, 4, 5, 2, 1]);
    expect(d.lives, 4);
    expect(d.message, isNotNull);
    expect(haptics.last, 'HapticFeedbackType.heavyImpact');

    // Reposer le doigt sur la pointe ne pénalise pas à nouveau.
    drag(d, [1]);
    expect(d.lives, 4);
    expect(d.message, isNull);
    // Reculer puis revenir au même point non plus.
    drag(d, [1, 2, 1]);
    expect(d.lives, 4);
    // Repartir puis retomber dans un cul-de-sac, si.
    drag(d, [0]);
    expect(d.lives, 4);
    drag(d, [0, 3, 4, 5, 2, 1]);
    expect(d.mistakes, 2);
  });

  test('repasser sur le trait le tronque jusqu’à cette case, avec un tic', () {
    final c = SnapController(_puzzle);
    c.start(0);
    [1, 2, 5, 4, 3].forEach(c.moveTo);
    haptics.clear();
    c.moveTo(1);
    expect(c.trail, [0, 1]);
    expect(haptics, ['HapticFeedbackType.lightImpact']);
    c.end();
    expect(c.lives, 5);
  });

  test('annuler rend le morceau effacé par mégarde', () {
    final c = SnapController(_puzzle);
    c.start(0);
    [1, 2, 5, 4, 3].forEach(c.moveTo);
    c.moveTo(1);
    c.end();
    c.undo();
    expect(c.trail, [0, 1, 2, 5, 4, 3]);
    c.undo();
    expect(c.trail, [0, 1, 2, 5, 4]);
    // Après un nouveau pas, le morceau effacé n'est plus rendu.
    c.start(1);
    c.moveTo(4);
    c.undo();
    expect(c.trail, [0, 1]);
  });

  test('avancer ou reprendre le trait efface le message', () {
    final c = SnapController(_puzzle);
    drag(c, [0, 3, 4, 5, 2, 1]);
    expect(c.message, isNotNull);
    c.moveTo(2);
    expect(c.message, isNull);
  });

  test('une case non voisine ou un numéro trop grand est refusé', () {
    final c = SnapController(_puzzle);
    drag(c, [0, 8, 4, 1, 2, 5, 8]);
    expect(c.trail, [0, 1, 2, 5]); // 8 porte le 3, avant le 2
  });

  test('la dernière vie perdue ne vibre pas ici (l’écran s’en charge)', () {
    final c = SnapController(_puzzle);
    for (var k = 0; k < 5; k++) {
      drag(c, [0]);
      haptics.clear();
      drag(c, [0, 3, 4, 5, 2, 1]);
    }
    expect(c.status, GameStatus.lost);
    expect(haptics, isNot(contains('HapticFeedbackType.heavyImpact')));
  });

  test('annuler retire un pas', () {
    final c = SnapController(_puzzle);
    drag(c, [0, 1, 2]);
    c.undo();
    expect(c.trail, [0, 1]);
    c
      ..undo()
      ..undo();
    expect(c.trail, [0]);
  });
}
