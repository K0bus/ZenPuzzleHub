import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/engine/game_controller.dart';
import 'package:zen_puzzle_hub/features/arrows/engine/arrows_engine.dart';
import 'package:zen_puzzle_hub/features/arrows/state/arrows_controller.dart';
import 'package:zen_puzzle_hub/features/arrows/ui/arrows_screen.dart';

/// 3 × 3 : la flèche 1 (ligne du haut, vers la droite) est bloquée par la
/// flèche 0 (colonne de droite, vers le bas).
final _puzzle = ArrowsPuzzle(
  size: 3,
  arrows: const [
    Arrow(id: 0, cells: [5, 2], dir: 2),
    Arrow(id: 1, cells: [1, 0], dir: 1),
  ],
  heights: List.filled(9, 1),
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

  test('libérer la route puis sortir gagne', () {
    final c = ArrowsController(_puzzle);
    expect(c.tapCell(0), isFalse);
    expect(c.blocked, 1);
    expect(c.lives, 4);
    expect(haptics, ['HapticFeedbackType.heavyImpact']);
    expect(c.tapCell(2), isTrue);
    expect(c.blocked, isNull);
    expect(c.message, isNull);
    expect(c.occupied[2], -1);
    expect(c.left, 1);
    expect(c.tapCell(1), isTrue);
    expect(c.status, GameStatus.won);
  });

  test('une case vide ne coûte rien', () {
    final c = ArrowsController(_puzzle);
    expect(c.tapCell(7), isFalse);
    expect(c.lives, 5);
  });

  test('la dernière vie perdue ne vibre pas ici (l’écran s’en charge)', () {
    final c = ArrowsController(_puzzle);
    for (var k = 0; k < 5; k++) {
      c.tapCell(0);
    }
    expect(c.status, GameStatus.lost);
    expect(haptics, List.filled(4, 'HapticFeedbackType.heavyImpact'));
    expect(c.tapCell(2), isFalse);
  });

  test('l’indice désigne une flèche libre qui en débloque une autre', () {
    final c = ArrowsController(_puzzle)..showHint();
    expect(c.hint!.cells, [5, 2]);
  });

  test('libellé d’une case pour le lecteur d’écran', () {
    final c = ArrowsController(_puzzle)..tapCell(0);
    expect(
      arrowCellLabel(c, 1),
      'Ligne 1, colonne 2, pointe de flèche, vers la droite, bloquée',
    );
    expect(
      arrowCellLabel(c, 2),
      'Ligne 1, colonne 3, corps de flèche, vers le bas',
    );
    expect(arrowCellLabel(c, 8), 'Ligne 3, colonne 3, vide');
  });
}
