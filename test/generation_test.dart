// Génération : chaque jeu × variante × difficulté × 50 graines doit terminer
// vite (< 500 ms) et produire un plateau valide et soluble.
import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_session.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/features/arrows/engine/arrows_engine.dart';
import 'package:zen_puzzle_hub/features/binary/engine/binary_engine.dart';
import 'package:zen_puzzle_hub/features/flood/engine/flood_engine.dart';
import 'package:zen_puzzle_hub/features/hashi/engine/hashi_engine.dart';
import 'package:zen_puzzle_hub/features/kings/engine/kings_engine.dart';
import 'package:zen_puzzle_hub/features/lights/engine/lights_engine.dart';
import 'package:zen_puzzle_hub/features/mahjong/engine/mahjong_engine.dart';
import 'package:zen_puzzle_hub/features/nonogram/engine/nonogram_engine.dart';
import 'package:zen_puzzle_hub/features/numbersum/engine/numbersum_engine.dart';
import 'package:zen_puzzle_hub/features/parcels/engine/parcels_engine.dart';
import 'package:zen_puzzle_hub/features/pipes/engine/pipes_engine.dart';
import 'package:zen_puzzle_hub/features/slide/engine/slide_engine.dart';
import 'package:zen_puzzle_hub/features/snap/engine/snap_engine.dart';
import 'package:zen_puzzle_hub/features/sudoku/engine/sudoku_engine.dart';
import 'package:zen_puzzle_hub/features/sudoku/engine/sudoku_rules.dart';
import 'package:zen_puzzle_hub/features/tents/engine/tents_engine.dart';

const seedsPerCase = 50;
const maxGenerationTime = Duration(milliseconds: 500);

/// Génère le plateau et renvoie la liste des défauts constatés (vide : valide).
typedef Check = List<String> Function(GameSession session);

/// Durée de la dernière génération (hors vérifications).
Duration lastGeneration = Duration.zero;

T timed<T>(T Function() generate) {
  final sw = Stopwatch()..start();
  final v = generate();
  lastGeneration = sw.elapsed;
  return v;
}

final checks = <GameKind, Check>{
  GameKind.sudoku: (s) {
    final p = timed(() => SudokuEngine.generate(s));
    final peers = buildPeers(p.spec);
    final bad = <String>[];
    for (var i = 0; i < p.spec.cellCount; i++) {
      if (p.solution[i] < 1 || p.solution[i] > p.spec.size) {
        bad.add('valeur hors bornes');
      }
      for (final q in peers[i]) {
        if (p.solution[q] == p.solution[i]) bad.add('doublon dans la solution');
      }
      if (p.givens[i] != 0 && p.givens[i] != p.solution[i]) {
        bad.add('indice incohérent');
      }
    }
    return bad;
  },
  GameKind.kings: (s) {
    final p = timed(() => KingsEngine.generate(s));
    final n = KingsEngine.sizeFor(s.difficulty);
    return [
      if (p.size != n) 'taille inattendue',
      if (KingsEngine.countSolutions(p.size, p.regions) != 1)
        'solution non unique',
    ];
  },
  GameKind.snap: (s) {
    final p = timed(() => SnapEngine.generate(s));
    final bad = <String>[];
    if (p.path.length != p.size * p.size) bad.add('chemin incomplet');
    if (p.path.toSet().length != p.path.length) bad.add('case répétée');
    for (var i = 1; i < p.path.length; i++) {
      if (!SnapEngine.adjacent(p.size, p.path[i - 1], p.path[i])) {
        bad.add('pas non adjacent');
      }
    }
    var last = 0;
    for (final cell in p.path) {
      final k = p.numbers[cell];
      if (k == null) continue;
      if (k != last + 1) bad.add('numéros hors ordre');
      last = k;
    }
    return bad;
  },
  GameKind.pipes: (s) {
    final p = timed(() => PipesEngine.generate(s));
    final flow = PipesEngine.flow(p.size, p.solved, p.sourceCell);
    return [
      if (!flow.contains(p.sinkCell)) 'la source ne rejoint pas l’arrivée',
      for (final c in p.checkpoints)
        if (!flow.contains(c)) 'étape non mouillée dans la solution',
    ];
  },
  GameKind.arrows: (s) {
    final p = timed(() => ArrowsEngine.generate(s));
    final n = p.size;
    final occupied = List<int>.filled(n * n, -1);
    for (final a in p.arrows) {
      for (final c in a.cells) {
        occupied[c] = a.id;
      }
    }
    // Résolution gloutonne : tant qu'une flèche est libre, on la retire.
    final left = {...p.arrows};
    var progress = true;
    while (left.isNotEmpty && progress) {
      progress = false;
      for (final a in left.toList()) {
        if (ArrowsEngine.isClear(n, occupied, a.head, a.dir)) {
          for (final c in a.cells) {
            occupied[c] = -1;
          }
          left.remove(a);
          progress = true;
        }
      }
    }
    return [if (left.isNotEmpty) '${left.length} flèches impossibles à sortir'];
  },
  GameKind.mahjong: (s) {
    final p = timed(() => MahjongEngine.generate(s));
    final count = <int, int>{};
    for (final t in p.tiles) {
      count[t.face] = (count[t.face] ?? 0) + 1;
    }
    return [
      if (p.tiles.length.isOdd) 'nombre de tuiles impair',
      if (count.values.any((v) => v.isOdd)) 'face sans paire',
    ];
  },
  GameKind.numberSum: (s) {
    final p = timed(() => NumberSumEngine.generate(s));
    return [if (NumberSumEngine.countSolutions(p) != 1) 'solution non unique'];
  },
  GameKind.lights: (s) {
    final p = timed(() => LightsEngine.generate(s));
    final sol = LightsEngine.solve(p.lit, p.size);
    return [
      if (sol == null) 'insoluble',
      if (sol != null && sol.length != p.minMoves) 'minMoves incohérent',
      if (!p.lit.contains(true)) 'déjà résolu',
    ];
  },
  GameKind.slide: (s) {
    final p = timed(() => SlideEngine.generate(s));
    return [
      if (!SlideEngine.isSolvable(p.tiles, p.size)) 'insoluble',
      if (SlideEngine.isSolved(p.tiles)) 'déjà résolu',
    ];
  },
  GameKind.flood: (s) {
    final p = timed(() => FloodEngine.generate(s));
    final sol = FloodEngine.solve(p.cells, p.size, p.colors);
    return [
      if (FloodEngine.isUniform(p.cells)) 'déjà uniforme',
      if (sol.length > p.budget)
        'budget (${p.budget}) < solution (${sol.length})',
    ];
  },
  GameKind.binary: (s) {
    final p = timed(() => BinaryEngine.generate(s));
    final rules = BinaryRules(p.size, p.hSigns, p.vSigns);
    return [
      if (rules.countSolutions(p.givens) != 1) 'solution non unique',
      if (s.variant == 'signs' && !p.hasSigns) 'aucun signe',
    ];
  },
  GameKind.tents: (s) {
    final p = timed(() => TentsEngine.generate(s));
    return [
      if (!TentsEngine.isValid(p, p.tents)) 'solution invalide',
      if (TentsEngine.countSolutions(p) != 1) 'solution non unique',
    ];
  },
  GameKind.hashi: (s) {
    final p = timed(() => HashiEngine.generate(s));
    return [
      if (!HashiEngine.isSolved(p, p.solution)) 'solution invalide',
      if (HashiEngine.countSolutions(p) != 1) 'solution non unique',
    ];
  },
  GameKind.nonogram: (s) {
    final p = timed(() => NonogramEngine.generate(s));
    return [
      if (NonogramEngine.countSolutions(p) != 1) 'solution non unique',
      if (!NonogramEngine.solveByLines(p).solved) 'non résoluble par lignes',
    ];
  },
  GameKind.parcels: (s) {
    final p = timed(() => ParcelsEngine.generate(s));
    return [
      if (!p.solution.every(p.fits)) 'solution invalide',
      if (ParcelsEngine.countSolutions(p) != 1) 'solution non unique',
      if (!ParcelsEngine.isLogical(p)) 'demande de deviner',
    ];
  },
};

void main() {
  for (final kind in GameKind.values) {
    final check = checks[kind];
    if (check == null) continue;
    group(kind.title, () {
      final twists = kind.twists.isEmpty
          ? const ['none']
          : kind.twists.map((t) => t.id).toList();
      for (final variant in kind.variants.map((v) => v.id)) {
        for (final twist in twists) {
          for (final d in Difficulty.values) {
            test('$variant/$twist ${d.name} × $seedsPerCase graines', () {
              final slow = <String>[];
              final invalid = <String>[];
              var worst = Duration.zero;
              for (var i = 0; i < seedsPerCase; i++) {
                final seed = 7919 * (i + 1) + d.index;
                final session = GameSession(
                  kind: kind,
                  type: SessionType.free,
                  difficulty: d,
                  seed: seed,
                  variant: variant,
                  twist: twist,
                );
                lastGeneration = Duration.zero;
                List<String> bad;
                try {
                  bad = check(session);
                } catch (e) {
                  bad = ['exception : $e'];
                }
                if (lastGeneration > worst) worst = lastGeneration;
                if (lastGeneration > maxGenerationTime) {
                  slow.add(
                    'graine $seed : ${lastGeneration.inMilliseconds} ms',
                  );
                }
                if (bad.isNotEmpty) invalid.add('graine $seed : $bad');
              }
              expect(invalid, isEmpty, reason: 'plateaux invalides');
              expect(slow, isEmpty, reason: 'génération lente (pire : $worst)');
            });
          }
        }
      }
    });
  }
}
