/// Description d'une grille de sudoku : taille, zones et contraintes en plus.
class SudokuSpec {
  const SudokuSpec({
    required this.size,
    required this.regions,
    this.irregular = false,
    this.diagonals = false,
    this.antiKnight = false,
  });

  /// Zones rectangulaires classiques ([boxRows] × [boxCols]).
  factory SudokuSpec.boxes(
    int size,
    int boxRows,
    int boxCols, {
    bool diagonals = false,
    bool antiKnight = false,
  }) => SudokuSpec(
    size: size,
    regions: boxRegions(size, boxRows, boxCols),
    diagonals: diagonals,
    antiKnight: antiKnight,
  );

  final int size;

  /// Zone de chaque case (index ligne * size + colonne).
  final List<int> regions;
  final bool irregular;

  /// « Croix en X » : chaque diagonale contient aussi chaque chiffre une fois.
  final bool diagonals;

  /// Deux cases à un saut de cavalier ne portent jamais le même chiffre.
  final bool antiKnight;

  int get cellCount => size * size;
}

List<int> boxRegions(int size, int boxRows, int boxCols) => [
  for (var r = 0; r < size; r++)
    for (var c = 0; c < size; c++)
      (r ~/ boxRows) * (size ~/ boxCols) + c ~/ boxCols,
];

/// Un groupe de cases qui doit contenir chaque chiffre une seule fois.
class SudokuUnit {
  const SudokuUnit(this.name, this.cells);

  /// « ligne », « colonne », « zone » ou « diagonale ».
  final String name;
  final List<int> cells;
}

List<SudokuUnit> buildUnits(SudokuSpec spec) {
  final n = spec.size;
  return [
    for (var r = 0; r < n; r++)
      SudokuUnit('ligne', [for (var c = 0; c < n; c++) r * n + c]),
    for (var c = 0; c < n; c++)
      SudokuUnit('colonne', [for (var r = 0; r < n; r++) r * n + c]),
    for (var z = 0; z < n; z++)
      SudokuUnit('zone', [
        for (var i = 0; i < spec.cellCount; i++)
          if (spec.regions[i] == z) i,
      ]),
    if (spec.diagonals) ...[
      SudokuUnit('diagonale', [for (var i = 0; i < n; i++) i * n + i]),
      SudokuUnit('diagonale', [for (var i = 0; i < n; i++) i * n + n - 1 - i]),
    ],
  ];
}

const _knightMoves = [
  (1, 2),
  (2, 1),
  (-1, 2),
  (-2, 1),
  (1, -2),
  (2, -1),
  (-1, -2),
  (-2, -1),
];

/// Cases qui « voient » chaque case (même unité ou saut de cavalier).
List<List<int>> buildPeers(SudokuSpec spec, [List<SudokuUnit>? units]) {
  final n = spec.size;
  final sets = List.generate(spec.cellCount, (_) => <int>{});
  for (final unit in units ?? buildUnits(spec)) {
    for (final a in unit.cells) {
      sets[a].addAll(unit.cells);
    }
  }
  if (spec.antiKnight) {
    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        for (final (dr, dc) in _knightMoves) {
          final rr = r + dr, cc = c + dc;
          if (rr >= 0 && rr < n && cc >= 0 && cc < n) {
            sets[r * n + c].add(rr * n + cc);
          }
        }
      }
    }
  }
  for (var i = 0; i < spec.cellCount; i++) {
    sets[i].remove(i);
  }
  return [for (final s in sets) s.toList()];
}

/// Un chiffre est-il compatible avec les cases déjà remplies ?
bool isCompatible(List<int> grid, List<List<int>> peers, int cell, int digit) {
  for (final p in peers[cell]) {
    if (grid[p] == digit) return false;
  }
  return true;
}
