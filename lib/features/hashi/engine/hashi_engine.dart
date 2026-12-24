import '../../../core/engine/difficulty.dart';
import '../../../core/engine/game_session.dart';
import '../../../core/seed/prng.dart';

/// Une île numérotée.
class HashiIsland {
  const HashiIsland(this.x, this.y, this.n);

  final int x;
  final int y;

  /// Nombre de ponts attendus.
  final int n;
}

/// Un pont possible entre deux îles voisines en ligne droite.
class HashiEdge {
  const HashiEdge(this.a, this.b, this.horizontal);

  /// Indices des îles (a avant b, en lecture gauche→droite / haut→bas).
  final int a;
  final int b;
  final bool horizontal;
}

class HashiPuzzle {
  HashiPuzzle({
    required this.width,
    required this.height,
    required this.islands,
    required this.edges,
    required this.solution,
  }) : crossings = _crossings(islands, edges),
       incident = _incident(islands.length, edges);

  final int width;
  final int height;
  final List<HashiIsland> islands;
  final List<HashiEdge> edges;

  /// Solution : 0, 1 ou 2 ponts par arête.
  final List<int> solution;

  /// Pour chaque arête, les arêtes qu'elle croise.
  final List<List<int>> crossings;

  /// Pour chaque île, ses arêtes possibles.
  final List<List<int>> incident;

  static List<List<int>> _incident(int n, List<HashiEdge> edges) {
    final out = List.generate(n, (_) => <int>[]);
    for (var e = 0; e < edges.length; e++) {
      out[edges[e].a].add(e);
      out[edges[e].b].add(e);
    }
    return out;
  }

  static List<List<int>> _crossings(
    List<HashiIsland> islands,
    List<HashiEdge> edges,
  ) {
    final out = List.generate(edges.length, (_) => <int>[]);
    for (var i = 0; i < edges.length; i++) {
      for (var j = i + 1; j < edges.length; j++) {
        final p = edges[i], q = edges[j];
        if (p.horizontal == q.horizontal) continue;
        final h = p.horizontal ? p : q, v = p.horizontal ? q : p;
        final hy = islands[h.a].y, vx = islands[v.a].x;
        if (vx > islands[h.a].x &&
            vx < islands[h.b].x &&
            hy > islands[v.a].y &&
            hy < islands[v.b].y) {
          out[i].add(j);
          out[j].add(i);
        }
      }
    }
    return out;
  }

  /// Arête reliant deux îles, ou -1.
  int edgeBetween(int a, int b) {
    for (final e in incident[a]) {
      final ed = edges[e];
      if ((ed.a == a && ed.b == b) || (ed.a == b && ed.b == a)) return e;
    }
    return -1;
  }
}

abstract final class HashiEngine {
  static HashiPuzzle generate(GameSession session) =>
      generateWith(Prng(session.seed), session.difficulty);

  static int sizeFor(Difficulty d) => switch (d) {
    Difficulty.easy => 7,
    Difficulty.medium => 9,
    Difficulty.hard => 11,
    Difficulty.expert => 13,
  };

  static int islandsFor(Difficulty d) => switch (d) {
    Difficulty.easy => 8,
    Difficulty.medium => 15,
    Difficulty.hard => 24,
    Difficulty.expert => 36,
  };

  static HashiPuzzle generateWith(Prng rng, Difficulty difficulty) {
    final size = sizeFor(difficulty);
    final target = islandsFor(difficulty);
    HashiPuzzle? last;
    for (var attempt = 0; attempt < 300; attempt++) {
      final p = _build(rng, size, target);
      if (p == null) continue;
      last = p;
      if (countSolutions(p) == 1) return p;
    }
    // Repli : une grille valide même si l'unicité n'a pas été prouvée.
    return last ?? _build(Prng(1), size, 3)!;
  }

  static HashiPuzzle? _build(Prng rng, int size, int target) {
    // 0 vide, 1 île, 2 pont horizontal, 3 pont vertical.
    final grid = List.filled(size * size, 0);
    final pos = <(int, int)>[];
    final links = <(int, int, int)>[]; // (a, b, ponts)
    final first = (rng.nextInt(size), rng.nextInt(size));
    grid[first.$2 * size + first.$1] = 1;
    pos.add(first);

    bool islandNear(int x, int y, {int? ignoreX, int? ignoreY}) {
      for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final nx = x + dx, ny = y + dy;
        if (nx < 0 || ny < 0 || nx >= size || ny >= size) continue;
        if (nx == ignoreX && ny == ignoreY) continue;
        if (grid[ny * size + nx] == 1) return true;
      }
      return false;
    }

    var tries = 0;
    while (pos.length < target && tries++ < 400) {
      final from = rng.nextInt(pos.length);
      final (fx, fy) = pos[from];
      final (dx, dy) = rng.pick(const [(1, 0), (-1, 0), (0, 1), (0, -1)]);
      final len = rng.range(2, 5);
      final tx = fx + dx * len, ty = fy + dy * len;
      if (tx < 0 || ty < 0 || tx >= size || ty >= size) continue;
      var clear = true;
      for (var k = 1; k <= len && clear; k++) {
        if (grid[(fy + dy * k) * size + fx + dx * k] != 0) clear = false;
      }
      if (!clear) continue;
      // La nouvelle île ne touche aucune autre île.
      if (islandNear(tx, ty, ignoreX: tx - dx, ignoreY: ty - dy)) continue;
      // Ni le départ de la corde ne doit déjà avoir un voisin sur cette ligne.
      final mark = dx != 0 ? 2 : 3;
      for (var k = 1; k < len; k++) {
        grid[(fy + dy * k) * size + fx + dx * k] = mark;
      }
      grid[ty * size + tx] = 1;
      pos.add((tx, ty));
      links.add((from, pos.length - 1, rng.nextBool(0.35) ? 2 : 1));
    }
    if (pos.length < target - 1 && pos.length < 3) return null;

    final islands0 = [for (final (x, y) in pos) (x, y)];
    // Arêtes candidates (voisines en ligne), puis ponts supplémentaires.
    final edges = candidateEdges([
      for (final (x, y) in islands0) HashiIsland(x, y, 0),
    ]);
    final solution = List.filled(edges.length, 0);
    int find(int a, int b) {
      for (var e = 0; e < edges.length; e++) {
        final ed = edges[e];
        if ((ed.a == a && ed.b == b) || (ed.a == b && ed.b == a)) return e;
      }
      return -1;
    }

    for (final (a, b, n) in links) {
      final e = find(a, b);
      if (e < 0) return null;
      solution[e] = n;
    }
    final probe = HashiPuzzle(
      width: size,
      height: size,
      islands: [for (final (x, y) in islands0) HashiIsland(x, y, 0)],
      edges: edges,
      solution: solution,
    );
    // Ponts en plus (cycles) quand aucun croisement n'est créé.
    final order = rng.shuffled(List.generate(edges.length, (i) => i));
    for (final e in order) {
      if (solution[e] != 0 || !rng.nextBool(0.45)) continue;
      if (probe.crossings[e].any((o) => solution[o] > 0)) continue;
      solution[e] = rng.nextBool(0.3) ? 2 : 1;
    }
    final degree = List.filled(pos.length, 0);
    for (var e = 0; e < edges.length; e++) {
      degree[edges[e].a] += solution[e];
      degree[edges[e].b] += solution[e];
    }
    if (degree.any((d) => d < 1 || d > 8)) return null;
    return HashiPuzzle(
      width: size,
      height: size,
      islands: [
        for (var i = 0; i < pos.length; i++)
          HashiIsland(pos[i].$1, pos[i].$2, degree[i]),
      ],
      edges: edges,
      solution: solution,
    );
  }

  /// Toutes les paires d'îles voisines en ligne droite (sans île entre elles).
  static List<HashiEdge> candidateEdges(List<HashiIsland> islands) {
    final edges = <HashiEdge>[];
    for (var i = 0; i < islands.length; i++) {
      HashiIsland isl = islands[i];
      int? right, down;
      for (var j = 0; j < islands.length; j++) {
        if (i == j) continue;
        final o = islands[j];
        if (o.y == isl.y && o.x > isl.x) {
          if (right == null || o.x < islands[right].x) right = j;
        }
        if (o.x == isl.x && o.y > isl.y) {
          if (down == null || o.y < islands[down].y) down = j;
        }
      }
      // Deux îles collées n'ont pas la place d'un pont.
      if (right != null && islands[right].x - isl.x >= 2) {
        edges.add(HashiEdge(i, right, true));
      }
      if (down != null && islands[down].y - isl.y >= 2) {
        edges.add(HashiEdge(i, down, false));
      }
    }
    return edges;
  }

  /// [counts] respecte les croisements et ne dépasse jamais un nombre d'île.
  static bool noCrossing(HashiPuzzle p, List<int> counts) {
    for (var e = 0; e < p.edges.length; e++) {
      if (counts[e] == 0) continue;
      if (p.crossings[e].any((o) => counts[o] > 0)) return false;
    }
    return true;
  }

  static List<int> degrees(HashiPuzzle p, List<int> counts) {
    final d = List.filled(p.islands.length, 0);
    for (var e = 0; e < p.edges.length; e++) {
      d[p.edges[e].a] += counts[e];
      d[p.edges[e].b] += counts[e];
    }
    return d;
  }

  /// Toutes les îles sont-elles reliées entre elles par les ponts posés ?
  static bool connected(HashiPuzzle p, List<int> counts) {
    final n = p.islands.length;
    if (n == 0) return true;
    final seen = List.filled(n, false);
    final stack = [0];
    seen[0] = true;
    var reached = 1;
    while (stack.isNotEmpty) {
      final i = stack.removeLast();
      for (final e in p.incident[i]) {
        if (counts[e] == 0) continue;
        final o = p.edges[e].a == i ? p.edges[e].b : p.edges[e].a;
        if (!seen[o]) {
          seen[o] = true;
          reached++;
          stack.add(o);
        }
      }
    }
    return reached == n;
  }

  /// Solution complète : chaque île a son compte, rien ne se croise et le
  /// réseau est d'un seul tenant.
  static bool isSolved(HashiPuzzle p, List<int> counts) {
    final d = degrees(p, counts);
    for (var i = 0; i < d.length; i++) {
      if (d[i] != p.islands[i].n) return false;
    }
    return noCrossing(p, counts) && connected(p, counts);
  }

  /// Compte les solutions (jusqu'à [limit]). Un budget borne l'effort :
  /// s'il est dépassé, on renvoie [limit] (grille jugée non fiable).
  static int countSolutions(
    HashiPuzzle p, {
    int limit = 2,
    int budget = 400000,
  }) {
    final n = p.islands.length;
    final m = p.edges.length;
    // Ordre : arêtes groupées par île de départ (ordre de lecture).
    final order = List.generate(m, (i) => i)
      ..sort((x, y) {
        final ex = p.edges[x], ey = p.edges[y];
        final c = _readIndex(p, ex.a).compareTo(_readIndex(p, ey.a));
        return c != 0 ? c : x.compareTo(y);
      });
    final counts = List.filled(m, 0);
    final need = [for (final i in p.islands) i.n];
    final undecided = [for (var i = 0; i < n; i++) p.incident[i].length];
    var found = 0;
    var nodes = 0;
    var blown = false;

    bool ok(int i) => need[i] >= 0 && need[i] <= 2 * undecided[i];

    void rec(int k) {
      if (found >= limit || blown) return;
      if (++nodes > budget) {
        blown = true;
        return;
      }
      if (k == m) {
        if (need.every((v) => v == 0) && connected(p, counts)) found++;
        return;
      }
      final e = order[k];
      final ed = p.edges[e];
      undecided[ed.a]--;
      undecided[ed.b]--;
      for (var c = 0; c <= 2; c++) {
        if (c > 0 && p.crossings[e].any((o) => counts[o] > 0)) break;
        counts[e] = c;
        need[ed.a] -= c;
        need[ed.b] -= c;
        if (ok(ed.a) && ok(ed.b)) rec(k + 1);
        need[ed.a] += c;
        need[ed.b] += c;
        counts[e] = 0;
      }
      undecided[ed.a]++;
      undecided[ed.b]++;
    }

    // Une île sans arête possible est insoluble.
    for (var i = 0; i < n; i++) {
      if (!ok(i)) return 0;
    }
    rec(0);
    return blown ? limit : found;
  }

  static int _readIndex(HashiPuzzle p, int i) =>
      p.islands[i].y * p.width + p.islands[i].x;
}
