import 'dart:math' as math;

import '../../../core/engine/difficulty.dart';
import '../../../core/engine/game_session.dart';
import '../../../core/seed/prng.dart';

/// Un rectangle de cases, bornes incluses.
class Parcel {
  const Parcel(this.top, this.left, this.bottom, this.right);

  /// Rectangle dont [a] et [b] sont deux coins opposés.
  factory Parcel.between(int a, int b, int n) {
    final ra = a ~/ n, ca = a % n, rb = b ~/ n, cb = b % n;
    return Parcel(
      math.min(ra, rb),
      math.min(ca, cb),
      math.max(ra, rb),
      math.max(ca, cb),
    );
  }

  final int top;
  final int left;
  final int bottom;
  final int right;

  int get height => bottom - top + 1;
  int get width => right - left + 1;
  int get area => height * width;

  bool containsCell(int cell, int n) {
    final r = cell ~/ n, c = cell % n;
    return r >= top && r <= bottom && c >= left && c <= right;
  }

  bool overlaps(Parcel o) =>
      top <= o.bottom && o.top <= bottom && left <= o.right && o.left <= right;

  /// Les deux rectangles partagent un bout de bord (un coin ne compte pas).
  bool borders(Parcel o) {
    final rows = math.min(bottom, o.bottom) - math.max(top, o.top);
    final cols = math.min(right, o.right) - math.max(left, o.left);
    return (rows == -1 && cols >= 0) || (cols == -1 && rows >= 0);
  }

  List<int> cells(int n) => [
    for (var r = top; r <= bottom; r++)
      for (var c = left; c <= right; c++) r * n + c,
  ];

  @override
  bool operator ==(Object other) =>
      other is Parcel &&
      other.top == top &&
      other.left == left &&
      other.bottom == bottom &&
      other.right == right;

  @override
  int get hashCode => Object.hash(top, left, bottom, right);

  @override
  String toString() => 'Parcel($top,$left → $bottom,$right)';
}

/// Un jardin à découper : [clues] donne pour chaque case son nombre, ou 0.
/// [solution] est l'unique découpage en rectangles qui contiennent chacun un
/// seul nombre, égal à leur surface.
class ParcelsPuzzle {
  const ParcelsPuzzle({
    required this.size,
    required this.clues,
    required this.solution,
  });

  final int size;
  final List<int> clues;
  final List<Parcel> solution;

  /// Case du seul nombre de [p], ou `null` s'il y en a zéro ou plusieurs.
  int? clueIn(Parcel p) {
    int? found;
    for (final cell in p.cells(size)) {
      if (clues[cell] == 0) continue;
      if (found != null) return null;
      found = cell;
    }
    return found;
  }

  /// [p] contient un seul nombre, égal à sa surface.
  bool fits(Parcel p) {
    final clue = clueIn(p);
    return clue != null && clues[clue] == p.area;
  }
}

/// Réglages d'une difficulté. Parmi [drafts] jardins, on garde celui qui
/// demande le plus d'étapes de déduction.
typedef _Level = ({int size, int maxArea, int maxSide, int drafts});

abstract final class ParcelsEngine {
  static ParcelsPuzzle generate(GameSession session) =>
      generateWith(Prng(session.seed), session.difficulty);

  static _Level _level(Difficulty d) => switch (d) {
    Difficulty.easy => (size: 5, maxArea: 6, maxSide: 4, drafts: 1),
    Difficulty.medium => (size: 7, maxArea: 8, maxSide: 5, drafts: 1),
    Difficulty.hard => (size: 9, maxArea: 10, maxSide: 5, drafts: 3),
    Difficulty.expert => (size: 11, maxArea: 12, maxSide: 6, drafts: 6),
  };

  static int sizeFor(Difficulty d) => _level(d).size;

  /// Tire un découpage, y place les nombres, puis déplace un nombre tant
  /// qu'un autre découpage est possible. Au bout de [_repairs] essais, on
  /// repart d'un nouveau découpage.
  static ParcelsPuzzle generateWith(Prng rng, Difficulty difficulty) {
    final level = _level(difficulty);
    (ParcelsPuzzle, int)? best;
    var made = 0;
    for (var attempt = 0; attempt < 2000 && made < level.drafts; attempt++) {
      final cut = _partition(rng, level);
      if (cut == null) continue;
      final draft = _number(rng, level.size, _turned(rng, level.size, cut));
      if (draft == null) continue;
      made++;
      if (best == null || draft.$2 > best.$2) best = draft;
    }
    if (best == null) throw StateError('aucun jardin à solution unique');
    return best.$1;
  }

  /// Retourne le découpage au hasard : il est tiré de haut en bas, ses petites
  /// parcelles finiraient sinon toujours du même côté.
  static List<Parcel> _turned(Prng rng, int n, List<Parcel> cut) {
    final flipRows = rng.nextBool(), flipCols = rng.nextBool();
    final swap = rng.nextBool();
    int turn(int cell) {
      var r = cell ~/ n, c = cell % n;
      if (flipRows) r = n - 1 - r;
      if (flipCols) c = n - 1 - c;
      return swap ? c * n + r : r * n + c;
    }

    return [
      for (final p in cut)
        Parcel.between(
          turn(p.top * n + p.left),
          turn(p.bottom * n + p.right),
          n,
        ),
    ];
  }

  static const _repairs = 60;

  /// Place les nombres du découpage [cut] ; renvoie aussi le nombre d'étapes
  /// de déduction.
  static (ParcelsPuzzle, int)? _number(Prng rng, int n, List<Parcel> cut) {
    final at = [for (final p in cut) rng.pick(p.cells(n))];
    for (var k = 0; k < _repairs; k++) {
      final clues = List.filled(n * n, 0);
      for (var i = 0; i < cut.length; i++) {
        clues[at[i]] = cut[i].area;
      }
      final solver = _Solver(n, clues, at);
      final found = solver.search(limit: 2);
      if (found.length == 1 && !solver.exhausted) {
        // Sans deviner : chaque parcelle se déduit de proche en proche.
        if (solver.guesses == 0) {
          return (
            ParcelsPuzzle(size: n, clues: clues, solution: cut),
            solver.rounds,
          );
        }
        final i = rng.nextInt(cut.length);
        at[i] = rng.pick(cut[i].cells(n));
        continue;
      }
      // Un autre découpage existe : on sort un nombre de sa parcelle « bis »,
      // ce qui rend ce découpage impossible.
      List<Parcel>? other;
      for (final s in found) {
        for (var i = 0; i < cut.length; i++) {
          if (s[i] != cut[i]) other = s;
        }
      }
      if (other == null) return null;
      final moved = rng.pick([
        for (var i = 0; i < cut.length; i++)
          if (other[i] != cut[i]) i,
      ]);
      at[moved] = rng.pick([
        for (final cell in cut[moved].cells(n))
          if (!other[moved].containsCell(cell, n)) cell,
      ]);
    }
    return null;
  }

  /// Découpage au hasard de la grille, sans parcelle d'une seule case.
  static List<Parcel>? _partition(Prng rng, _Level level) {
    final n = level.size;
    final used = List.filled(n * n, false);
    final out = <Parcel>[];
    var steps = 0;

    bool fill(int from) {
      if (++steps > 600) return false;
      var cell = from;
      while (cell < n * n && used[cell]) {
        cell++;
      }
      if (cell == n * n) return true;
      final r = cell ~/ n, c = cell % n;
      // Toutes les parcelles libres dont le coin haut gauche est [cell].
      final options = <(Parcel, double)>[];
      var wide = math.min(level.maxSide, n - c);
      for (var h = 1; h <= level.maxSide && r + h <= n; h++) {
        var w = 0;
        while (w < wide && !used[(r + h - 1) * n + c + w]) {
          w++;
        }
        wide = w;
        if (w == 0) break;
        for (var k = 1; k <= w; k++) {
          final area = h * k;
          if (area < 2 || area > level.maxArea) continue;
          options.add((
            Parcel(r, c, r + h - 1, c + k - 1),
            rng.nextDouble() / _taste(h, k),
          ));
        }
      }
      options.sort((a, b) => a.$2.compareTo(b.$2));
      for (final (p, _) in options) {
        final cells = p.cells(n);
        for (final i in cells) {
          used[i] = true;
        }
        out.add(p);
        if (fill(cell + 1)) return true;
        out.removeLast();
        for (final i in cells) {
          used[i] = false;
        }
        if (steps > 600) return false;
      }
      return false;
    }

    return fill(0) ? out : null;
  }

  /// Préférence pour une forme : peu de dominos et de longues bandes.
  static double _taste(int h, int w) {
    if (h == 1 || w == 1) {
      return switch (h * w) {
        2 => 0.5,
        3 => 1.2,
        4 => 0.9,
        _ => 0.4,
      };
    }
    return 2;
  }

  /// Nombre de découpages valides, plafonné à [limit] ; `null` si la
  /// recherche a été interrompue.
  static int? countSolutions(ParcelsPuzzle p, {int limit = 2}) {
    final solver = _Solver(
      p.size,
      p.clues,
      _clueCells(p.clues),
      budget: 200000,
    );
    final found = solver.search(limit: limit);
    return solver.exhausted ? null : found.length;
  }

  /// Le jardin se résout par déductions successives, sans hypothèse.
  static bool isLogical(ParcelsPuzzle p) {
    final solver = _Solver(p.size, p.clues, _clueCells(p.clues));
    return solver.search(limit: 2).length == 1 && solver.guesses == 0;
  }

  /// Places possibles de chaque nombre non servi, une fois [placed] posées.
  static Map<int, List<Parcel>> openPlaces(
    ParcelsPuzzle p,
    Iterable<Parcel> placed,
  ) {
    final n = p.size;
    return {
      for (final cell in _clueCells(p.clues))
        if (!placed.any((q) => q.containsCell(cell, n)))
          cell: [
            for (final q in candidates(p.clues, n, cell))
              if (!placed.any(q.overlaps)) q,
          ],
    };
  }

  static List<int> _clueCells(List<int> clues) => [
    for (var i = 0; i < clues.length; i++)
      if (clues[i] != 0) i,
  ];

  /// Rectangles de la bonne surface autour du nombre de [cell], sans autre
  /// nombre dedans.
  static List<Parcel> candidates(List<int> clues, int n, int cell) {
    final area = clues[cell], r = cell ~/ n, c = cell % n;
    final out = <Parcel>[];
    for (var h = 1; h <= area && h <= n; h++) {
      if (area % h != 0) continue;
      final w = area ~/ h;
      if (w > n) continue;
      for (var top = math.max(0, r - h + 1); top <= r && top + h <= n; top++) {
        for (
          var left = math.max(0, c - w + 1);
          left <= c && left + w <= n;
          left++
        ) {
          final p = Parcel(top, left, top + h - 1, left + w - 1);
          if (p.cells(n).every((i) => i == cell || clues[i] == 0)) out.add(p);
        }
      }
    }
    return out;
  }
}

/// Solveur exact : déductions répétées, puis retour arrière borné.
class _Solver {
  _Solver(this.n, List<int> clues, List<int> at, {this.budget = 400})
    : count = at.length {
    for (var i = 0; i < at.length; i++) {
      for (final p in ParcelsEngine.candidates(clues, n, at[i])) {
        _clue.add(i);
        _parcel.add(p);
        _cells.add(p.cells(n));
      }
    }
  }

  final int n;

  /// Nombre de parcelles attendues.
  final int count;

  /// Hypothèses autorisées avant d'abandonner.
  final int budget;

  // Places candidates : nombre servi, rectangle et cases.
  final List<int> _clue = [];
  final List<Parcel> _parcel = [];
  final List<List<int>> _cells = [];

  int guesses = 0;

  /// Passes de déduction effectuées.
  int rounds = 0;
  bool exhausted = false;

  /// Jusqu'à [limit] solutions, chacune dans l'ordre des nombres.
  List<List<Parcel>> search({required int limit}) {
    final found = <List<Parcel>>[];
    _explore(List.generate(_clue.length, (i) => i), found, limit);
    return found;
  }

  void _explore(List<int> start, List<List<Parcel>> found, int limit) {
    final alive = _deduce(start);
    if (alive == null) return;
    if (alive.length == count) {
      // Une place par nombre, toutes compatibles : c'est une solution.
      found.add([for (final k in alive) _parcel[k]]);
      return;
    }
    final left = List.filled(count, 0);
    for (final k in alive) {
      left[_clue[k]]++;
    }
    var pick = -1;
    for (var i = 0; i < count; i++) {
      if (left[i] > 1 && (pick < 0 || left[i] < left[pick])) pick = i;
    }
    for (final k in alive) {
      if (_clue[k] != pick) continue;
      if (found.length >= limit || exhausted) return;
      if (++guesses > budget) {
        exhausted = true;
        return;
      }
      _explore(
        [
          for (final j in alive)
            if (_clue[j] != pick || j == k) j,
        ],
        found,
        limit,
      );
    }
  }

  /// Retire les places impossibles jusqu'à stabilité ; `null` si un nombre ou
  /// une case se retrouve sans solution.
  List<int>? _deduce(List<int> start) {
    final cellCount = n * n;
    var alive = start;
    while (true) {
      rounds++;
      final left = List.filled(count, 0);
      for (final k in alive) {
        left[_clue[k]]++;
      }
      if (left.contains(0)) return null;

      // Par case : à quel nombre elle revient à coup sûr (toutes ses places
      // la couvrent), et le seul nombre qui peut l'atteindre.
      final owner = List.filled(cellCount, -1);
      final only = List.filled(cellCount, -1);
      final seenBy = List.filled(cellCount, -1);
      final seen = List.filled(cellCount, 0);
      for (final k in alive) {
        final i = _clue[k];
        for (final cell in _cells[k]) {
          // Les places d'un même nombre se suivent dans [alive].
          if (seenBy[cell] != i) {
            only[cell] = only[cell] == -1 ? i : -2;
            seenBy[cell] = i;
            seen[cell] = 0;
          }
          if (++seen[cell] == left[i]) {
            if (owner[cell] != -1) return null;
            owner[cell] = i;
          }
        }
      }
      final needed = List.filled(count, 0);
      for (final i in only) {
        if (i == -1) return null;
        if (i >= 0) needed[i]++;
      }

      final next = <int>[];
      for (final k in alive) {
        final i = _clue[k];
        var must = 0;
        var ok = true;
        for (final cell in _cells[k]) {
          if (owner[cell] != -1 && owner[cell] != i) {
            ok = false;
            break;
          }
          if (only[cell] == i) must++;
        }
        if (ok && must == needed[i]) next.add(k);
      }
      if (next.length == alive.length) return alive;
      alive = next;
    }
  }
}
