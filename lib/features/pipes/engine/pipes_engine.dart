import '../../../core/engine/difficulty.dart';
import '../../../core/engine/game_session.dart';
import '../../../core/seed/prng.dart';

/// Ouvertures d'une tuile : bit 0 nord, 1 est, 2 sud, 3 ouest.
abstract final class Dir {
  static const n = 1, e = 2, s = 4, w = 8;
  static const all = [n, e, s, w];

  static int opposite(int d) => switch (d) {
    n => s,
    e => w,
    s => n,
    _ => e,
  };

  /// Rotation d'un quart de tour dans le sens horaire.
  static int rotate(int mask, [int turns = 1]) {
    var m = mask;
    for (var k = 0; k < turns % 4; k++) {
      m = ((m << 1) | (m >> 3)) & 15;
    }
    return m;
  }
}

class PipesPuzzle {
  const PipesPuzzle({
    required this.size,
    required this.solved,
    required this.turns,
    required this.sourceRow,
    required this.sinkRow,
    required this.route,
    required this.checkpoints,
    required this.maxMoves,
  });

  final int size;

  /// Tuiles bien orientées.
  final List<int> solved;

  /// Quarts de tour appliqués au départ à chaque tuile.
  final List<int> turns;

  /// La source entre par l'ouest de (sourceRow, 0) ; l'arrivée sort par l'est
  /// de (sinkRow, size - 1).
  final int sourceRow;
  final int sinkRow;

  /// Chemin de la source à l'arrivée.
  final List<int> route;

  /// Étapes obligatoires (cases de la route).
  final List<int> checkpoints;

  /// Nombre de coups autorisés (`null` : illimité).
  final int? maxMoves;

  int get sourceCell => sourceRow * size;
  int get sinkCell => sinkRow * size + size - 1;

  List<int> get start => [
    for (var i = 0; i < solved.length; i++) Dir.rotate(solved[i], turns[i]),
  ];
}

abstract final class PipesEngine {
  static PipesPuzzle generate(GameSession session) =>
      generateWith(Prng(session.seed), session.difficulty);

  static int sizeFor(Difficulty d) => switch (d) {
    Difficulty.easy => 5,
    Difficulty.medium => 6,
    Difficulty.hard => 7,
    Difficulty.expert => 8,
  };

  static PipesPuzzle generateWith(Prng rng, Difficulty difficulty) {
    final n = sizeFor(difficulty);
    for (var attempt = 0; attempt < 200; attempt++) {
      final sourceRow = rng.nextInt(n), sinkRow = rng.nextInt(n);
      final route = _route(n, sourceRow * n, sinkRow * n + n - 1, rng);
      if (route == null || route.length < n * n * 0.35) continue;
      final masks = List<int>.filled(n * n, 0);
      void link(int a, int b) {
        final d = _dirTo(n, a, b);
        masks[a] |= d;
        masks[b] |= Dir.opposite(d);
      }

      for (var k = 0; k + 1 < route.length; k++) {
        link(route[k], route[k + 1]);
      }
      masks[route.first] |= Dir.w;
      masks[route.last] |= Dir.e;
      // Les autres cases forment des branches greffées sur la route.
      final inTree = route.toSet();
      while (inTree.length < n * n) {
        final i = rng.nextInt(n * n);
        if (inTree.contains(i)) continue;
        final attach = _neighbors(n, i).where(inTree.contains).toList();
        if (attach.isEmpty) continue;
        final j = rng.pick(attach);
        // Pas de branche sur la source ni l'arrivée : leurs côtés sont pris.
        if (j == route.first || j == route.last) continue;
        link(i, j);
        inTree.add(i);
      }
      final turns = List.generate(n * n, (_) => rng.nextInt(4));
      var minMoves = 0;
      for (final cell in route) {
        minMoves += movesToSolve(
          masks[cell],
          Dir.rotate(masks[cell], turns[cell]),
        );
      }
      if (minMoves < route.length ~/ 3) continue;
      final checkpointCount = switch (difficulty) {
        Difficulty.easy => 0,
        Difficulty.medium => 1,
        Difficulty.hard => 2,
        Difficulty.expert => 3,
      };
      final inner = route.sublist(1, route.length - 1);
      final checkpoints = rng.shuffled(inner).take(checkpointCount).toList();
      final maxMoves = switch (difficulty) {
        Difficulty.easy => null,
        Difficulty.medium => minMoves * 3 + 8,
        Difficulty.hard => minMoves * 2 + 6,
        Difficulty.expert => (minMoves * 1.6).round() + 4,
      };
      return PipesPuzzle(
        size: n,
        solved: masks,
        turns: turns,
        sourceRow: sourceRow,
        sinkRow: sinkRow,
        route: route,
        checkpoints: checkpoints,
        maxMoves: maxMoves,
      );
    }
    throw StateError('Aucune route de tuyaux');
  }

  /// Nombre de quarts de tour pour retrouver l'orientation résolue.
  static int movesToSolve(int solved, int current) {
    for (var k = 0; k < 4; k++) {
      if (Dir.rotate(current, k) == solved) return k;
    }
    return 0;
  }

  static List<int>? _route(int n, int from, int to, Prng rng) {
    final path = [from];
    final seen = {from};
    var budget = 20000;
    bool rec(int i) {
      if (--budget < 0) return false;
      if (i == to) return path.length >= n * n * 0.35;
      for (final j in rng.shuffled(_neighbors(n, i))) {
        if (seen.contains(j)) continue;
        seen.add(j);
        path.add(j);
        if (rec(j)) return true;
        path.removeLast();
        seen.remove(j);
      }
      return false;
    }

    return rec(from) ? path : null;
  }

  static List<int> _neighbors(int n, int i) {
    final r = i ~/ n, c = i % n;
    return [
      if (r > 0) i - n,
      if (r < n - 1) i + n,
      if (c > 0) i - 1,
      if (c < n - 1) i + 1,
    ];
  }

  static int _dirTo(int n, int a, int b) {
    if (b == a - n) return Dir.n;
    if (b == a + n) return Dir.s;
    if (b == a + 1) return Dir.e;
    return Dir.w;
  }

  /// Voisin de [i] dans la direction [d], ou -1 au bord du plateau.
  static int neighbor(int n, int i, int d) {
    final r = i ~/ n, c = i % n;
    return switch (d) {
      Dir.n => r > 0 ? i - n : -1,
      Dir.s => r < n - 1 ? i + n : -1,
      Dir.e => c < n - 1 ? i + 1 : -1,
      _ => c > 0 ? i - 1 : -1,
    };
  }

  /// Cases atteintes par l'eau, dans l'ordre d'arrivée, avec le côté par
  /// lequel l'eau y entre (la source entre par l'ouest).
  static Map<int, int> flowEntries(int n, List<int> masks, int sourceCell) {
    if (masks[sourceCell] & Dir.w == 0) return {};
    final entries = <int, int>{sourceCell: Dir.w};
    final queue = [sourceCell];
    for (var head = 0; head < queue.length; head++) {
      final i = queue[head];
      for (final d in Dir.all) {
        if (masks[i] & d == 0) continue;
        final j = neighbor(n, i, d);
        if (j < 0 || masks[j] & Dir.opposite(d) == 0) continue;
        if (entries.containsKey(j)) continue;
        entries[j] = Dir.opposite(d);
        queue.add(j);
      }
    }
    return entries;
  }

  /// Cases atteintes par l'eau depuis la source, pour l'état [masks].
  static Set<int> flow(int n, List<int> masks, int sourceCell) =>
      flowEntries(n, masks, sourceCell).keys.toSet();
}
