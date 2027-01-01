// Une même graine doit toujours donner la même grille (défi du jour,
// reprise de partie) : ces empreintes datent d'avant l'accélération des
// générateurs et ne doivent changer qu'avec un changement de règles voulu.
import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_controller.dart';
import 'package:zen_puzzle_hub/core/seed/prng.dart';
import 'package:zen_puzzle_hub/features/binary/engine/binary_engine.dart';
import 'package:zen_puzzle_hub/features/flood/engine/flood_engine.dart';
import 'package:zen_puzzle_hub/features/sudoku/engine/sudoku_engine.dart';

/// Empreinte de dix grilles par difficulté.
List<int> _prints(Iterable<int> Function(Prng rng, Difficulty d) grid) => [
  for (final d in Difficulty.values)
    gridHash([for (var s = 1; s <= 10; s++) ...grid(Prng(s * 7919), d)]),
];

void main() {
  // L'écriture en deux moitiés sert au web ; elle doit rester un vrai produit.
  test('mul32 est le produit sur 32 bits', () {
    final rng = Prng(5);
    for (var i = 0; i < 2000; i++) {
      final a = rng.nextUint32(), b = rng.nextUint32();
      expect(mul32(a, b), (a * b) & 0xFFFFFFFF);
    }
    expect(mul32(0xFFFFFFFF, 0xFFFFFFFF), 1);
  });

  for (final signs in [false, true]) {
    test('Binaire ${signs ? 'avec' : 'sans'} signes', () {
      expect(
        _prints((rng, d) {
          final p = BinaryEngine.generateWith(rng, d, signs: signs);
          return [...p.solution, ...p.givens, ...p.hSigns, ...p.vSigns];
        }),
        signs
            ? const [2060026987, 2657860072, 2735962987, 28114038]
            : const [728433103, 2202158316, 40198692, 3791215001],
      );
    });
  }

  test('Inondation', () {
    expect(
      _prints((rng, d) {
        final p = FloodEngine.generateWith(rng, d);
        return [...p.cells, ...p.solution, p.budget];
      }),
      const [1210388750, 4019480474, 2053797922, 2954968064],
    );
  });

  const sudoku = {
    'classic9': [2596991606, 2075727907, 1979060446, 722215370],
    'mini6': [1294911764, 3182959782, 1862914193, 3842004178],
    'jigsaw6': [1654624636, 3422611220, 3780342913, 1598453486],
    'jigsaw9': [3693132635, 2825559670, 985088795, 2466621429],
    'x9': [2714982243, 4174729759, 1801188532, 1228064524],
    'knight9': [1556242037, 76903767, 2331724200, 3517739321],
  };
  for (final MapEntry(key: variant, value: prints) in sudoku.entries) {
    test('Sudoku $variant', () {
      expect(
        _prints((rng, d) {
          final p = SudokuEngine.generateWith(rng, variant, d);
          return [...p.spec.regions, ...p.givens, ...p.solution];
        }),
        prints,
      );
    });
  }
}
