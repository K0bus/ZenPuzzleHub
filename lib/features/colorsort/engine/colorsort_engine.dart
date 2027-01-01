import 'dart:typed_data';

import '../../../core/engine/difficulty.dart';
import '../../../core/engine/game_session.dart';
import '../../../core/seed/prng.dart';

/// Un versement : [count] unités de [color] passent de [from] vers [to].
class Pour {
  const Pour(this.from, this.to, this.count, this.color);

  final int from;
  final int to;
  final int count;
  final int color;

  @override
  String toString() => 'Pour($from→$to ×$count c$color)';
}

/// Plateau de départ : des tubes (du fond vers le sommet) de capacité fixe.
class ColorSortPuzzle {
  const ColorSortPuzzle({
    required this.colors,
    required this.capacity,
    required this.tubes,
  });

  final int colors;

  /// Unités qu'un tube peut contenir (et nombre d'unités de chaque couleur).
  final int capacity;
  final List<List<int>> tubes;
}

abstract final class ColorSortEngine {
  static ColorSortPuzzle generate(GameSession session) =>
      generateWith(Prng(session.seed), session.difficulty);

  static int colorsFor(Difficulty d) => switch (d) {
    Difficulty.easy => 4,
    Difficulty.medium => 6,
    Difficulty.hard => 8,
    Difficulty.expert => 10,
  };

  /// Tubes vides au départ.
  static int emptyFor(Difficulty d) => switch (d) {
    Difficulty.easy => 2,
    Difficulty.medium => 2,
    Difficulty.hard => 2,
    Difficulty.expert => 2,
  };

  static int capacityFor(Difficulty d) => switch (d) {
    Difficulty.easy => 3,
    Difficulty.medium => 4,
    Difficulty.hard => 4,
    Difficulty.expert => 5,
  };

  /// Génère un plateau toujours soluble : un mélange aléatoire vérifié par le
  /// solveur et, à défaut, une marche à rebours depuis l'état résolu (qui
  /// garantit la solution par construction).
  static ColorSortPuzzle generateWith(Prng rng, Difficulty difficulty) {
    final colors = colorsFor(difficulty);
    final cap = capacityFor(difficulty);
    final empty = emptyFor(difficulty);
    for (var attempt = 0; attempt < 12; attempt++) {
      final units = rng.shuffled([
        for (var c = 0; c < colors; c++)
          for (var k = 0; k < cap; k++) c,
      ]);
      final tubes = <List<int>>[
        for (var t = 0; t < colors; t++) units.sublist(t * cap, (t + 1) * cap),
        for (var t = 0; t < empty; t++) <int>[],
      ];
      if (tubes.any((t) => t.isNotEmpty && isDone(t, cap))) continue;
      if (solve(tubes, cap, maxNodes: 20000) != null) {
        return ColorSortPuzzle(colors: colors, capacity: cap, tubes: tubes);
      }
    }
    return ColorSortPuzzle(
      colors: colors,
      capacity: cap,
      tubes: _scramble(rng, colors, cap, empty),
    );
  }

  /// Exposé pour les tests : la marche à rebours seule.
  static List<List<int>> scrambleForTest(
    Prng rng,
    int colors,
    int cap,
    int empty,
  ) => _scramble(rng, colors, cap, empty);

  /// Part de l'état résolu et défait des versements au hasard.
  static List<List<int>> _scramble(Prng rng, int colors, int cap, int empty) {
    final tubes = <List<int>>[
      for (var c = 0; c < colors; c++) List.generate(cap, (_) => c),
      for (var t = 0; t < empty; t++) <int>[],
    ];
    final n = tubes.length;
    var mixed = 0;
    for (var step = 0; step < 4000 && mixed < colors * cap * 3; step++) {
      final b = rng.nextInt(n); // tube qui « rend » des unités
      final a = rng.nextInt(n); // tube qui les reçoit en arrière
      if (a == b || tubes[b].isEmpty) continue;
      final color = tubes[b].last;
      var run = 0;
      while (run < tubes[b].length &&
          tubes[b][tubes[b].length - 1 - run] == color) {
        run++;
      }
      final j = rng.range(1, run);
      if (tubes[a].length + j > cap) continue;
      // Le versement direct doit rendre exactement ces j unités.
      if (j == run && j != tubes[b].length) continue;
      final topA = tubes[a].isEmpty ? -1 : tubes[a].last;
      final bFull = tubes[b].length == cap;
      if (topA == color && !bFull) continue;
      for (var k = 0; k < j; k++) {
        tubes[b].removeLast();
        tubes[a].add(color);
      }
      mixed++;
    }
    return tubes;
  }

  // --- Règles ---------------------------------------------------------------

  /// Tube plein d'une seule couleur.
  static bool isDone(List<int> tube, int cap) =>
      tube.length == cap && tube.every((c) => c == tube.first);

  /// Gagné : chaque tube est vide ou plein d'une seule couleur.
  static bool isSolved(List<List<int>> tubes, int cap) =>
      tubes.every((t) => t.isEmpty || isDone(t, cap));

  /// Unités de la couche supérieure (couleurs identiques contiguës).
  static int topRun(List<int> tube) {
    if (tube.isEmpty) return 0;
    var run = 1;
    while (run < tube.length && tube[tube.length - 1 - run] == tube.last) {
      run++;
    }
    return run;
  }

  /// Unités versées de [from] vers [to] ; 0 si le versement est impossible.
  static int pourable(List<List<int>> tubes, int cap, int from, int to) {
    if (from == to) return 0;
    final src = tubes[from], dst = tubes[to];
    if (src.isEmpty || dst.length >= cap) return 0;
    if (dst.isNotEmpty && dst.last != src.last) return 0;
    final run = topRun(src);
    final room = cap - dst.length;
    return run < room ? run : room;
  }

  /// Applique un versement (le modifie en place) ; `null` s'il est impossible.
  static Pour? pour(List<List<int>> tubes, int cap, int from, int to) {
    final n = pourable(tubes, cap, from, to);
    if (n == 0) return null;
    final color = tubes[from].last;
    for (var k = 0; k < n; k++) {
      tubes[from].removeLast();
      tubes[to].add(color);
    }
    return Pour(from, to, n, color);
  }

  /// Défait un versement appliqué.
  static void undo(List<List<int>> tubes, Pour p) {
    for (var k = 0; k < p.count; k++) {
      tubes[p.to].removeLast();
      tubes[p.from].add(p.color);
    }
  }

  // --- Solveur --------------------------------------------------------------

  // Le solveur range un tube dans un entier : 4 bits par unité (couleur + 1),
  // le sommet dans les bits de poids faible, 0 pour un tube vide.

  static int _pack(List<int> tube) =>
      tube.fold(0, (packed, color) => packed << 4 | (color + 1));

  static int _packedLength(int tube) => (tube.bitLength + 3) >> 2;

  /// Unités de la couche supérieure d'un tube compact non vide.
  static int _packedRun(int tube) {
    final top = tube & 15;
    var run = 1;
    while ((tube >>= 4) & 15 == top) {
      run++;
    }
    return run;
  }

  /// Produit sur 32 bits, exact aussi en JavaScript (où un entier n'a que 53
  /// bits utiles).
  static int _mul(int a, int b) =>
      ((a & 0xFFFF) * b + ((((a >>> 16) * b) & 0xFFFF) << 16)) & 0xFFFFFFFF;

  /// Part d'un tube dans la clé d'un état. La clé est la somme de ces parts :
  /// elle ignore l'ordre des tubes et se met à jour en ne touchant que les
  /// deux tubes d'un versement. Chaque part tient sur 48 bits, donc la somme
  /// de 16 tubes reste exacte sur toutes les plateformes.
  static int _mix(int tube) {
    var z = (tube + 1) & 0xFFFFFFFF;
    z = _mul(z ^ (z >>> 16), 0x85EBCA6B);
    z = _mul(z ^ (z >>> 13), 0xC2B2AE35);
    final low = z ^ (z >>> 16);
    final high = _mul(low ^ 0x9E3779B9, 0x27D4EB2F) >>> 16;
    return high * 0x100000000 + low;
  }

  /// Heuristique d'un tube compact : 0 s'il est vide ou terminé. Plus la somme
  /// des tubes est basse, plus on est proche de la fin (0 : gagné).
  static int _cost(int tube, int cap) {
    if (tube == 0) return 0;
    var breaks = 0, length = 1;
    for (var t = tube; t >> 4 != 0; t >>= 4) {
      if (t & 15 != (t >> 4) & 15) breaks++;
      length++;
    }
    return breaks == 0 && length == cap ? 0 : 2 + 3 * breaks;
  }

  /// Cherche une suite de versements qui résout [start] (recherche gloutonne
  /// « meilleur d'abord »). `null` si rien n'est trouvé dans [maxNodes] états.
  static List<Pour>? solve(
    List<List<int>> start,
    int cap, {
    int maxNodes = 60000,
  }) {
    assert(cap <= 8 && start.length <= 16);
    assert(start.every((t) => t.every((c) => c < 15)));
    if (isSolved(start, cap)) return const [];
    final root = Uint32List.fromList([for (final t in start) _pack(t)]);
    final n = root.length;
    final seen = <int>{root.fold(0, (key, t) => key + _mix(t))};
    final open = _Heap()
      ..add(
        _Node(root.fold(0, (sum, t) => sum + _cost(t, cap)), seen.first, root),
      );
    var nodes = 0;
    while (open.isNotEmpty && nodes < maxNodes) {
      final node = open.removeFirst();
      nodes++;
      final tubes = node.tubes;
      for (var from = 0; from < n; from++) {
        final src = tubes[from];
        if (src == 0) continue;
        final color = src & 15;
        final run = _packedRun(src);
        final srcMono = run == _packedLength(src);
        // Coût et clé sans la source.
        final cost = node.cost - _cost(src, cap);
        final key = node.key - _mix(src);
        for (var to = 0; to < n; to++) {
          if (to == from) continue;
          final dst = tubes[to];
          // Un tube uniforme vers un tube vide : tourner en rond.
          if (dst == 0 ? srcMono : dst & 15 != color) continue;
          final room = cap - _packedLength(dst);
          if (room <= 0) continue;
          final count = run < room ? run : room;
          final newSrc = src >> 4 * count;
          var newDst = dst;
          for (var k = 0; k < count; k++) {
            newDst = newDst << 4 | color;
          }
          final newKey = key - _mix(dst) + _mix(newSrc) + _mix(newDst);
          if (!seen.add(newKey)) continue;
          final next = Uint32List.fromList(tubes)
            ..[from] = newSrc
            ..[to] = newDst;
          final child = _Node(
            cost - _cost(dst, cap) + _cost(newSrc, cap) + _cost(newDst, cap),
            newKey,
            next,
            node,
            Pour(from, to, count, color - 1),
          );
          if (child.cost == 0) return child.path();
          open.add(child);
        }
      }
    }
    return null;
  }
}

/// Un état exploré par le solveur : ses tubes compacts, son coût et sa clé.
class _Node {
  _Node(this.cost, this.key, this.tubes, [this.parent, this.move]);

  final int cost;
  final int key;
  final Uint32List tubes;
  final _Node? parent;
  final Pour? move;

  List<Pour> path() {
    final out = <Pour>[];
    _Node node = this;
    while (node.parent != null) {
      out.add(node.move!);
      node = node.parent!;
    }
    return out.reversed.toList();
  }
}

/// Tas binaire min sur le coût.
class _Heap {
  final List<_Node> _a = [];

  bool get isNotEmpty => _a.isNotEmpty;

  void add(_Node n) {
    _a.add(n);
    var i = _a.length - 1;
    while (i > 0) {
      final p = (i - 1) ~/ 2;
      if (_a[p].cost <= _a[i].cost) break;
      final t = _a[p];
      _a[p] = _a[i];
      _a[i] = t;
      i = p;
    }
  }

  _Node removeFirst() {
    final top = _a.first;
    final last = _a.removeLast();
    if (_a.isNotEmpty) {
      _a[0] = last;
      var i = 0;
      while (true) {
        final l = 2 * i + 1, r = l + 1;
        var m = i;
        if (l < _a.length && _a[l].cost < _a[m].cost) m = l;
        if (r < _a.length && _a[r].cost < _a[m].cost) m = r;
        if (m == i) break;
        final t = _a[m];
        _a[m] = _a[i];
        _a[i] = t;
        i = m;
      }
    }
    return top;
  }
}
