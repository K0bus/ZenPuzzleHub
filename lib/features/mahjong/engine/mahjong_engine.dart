import 'dart:math' as math;

import '../../../core/engine/difficulty.dart';
import '../../../core/engine/game_session.dart';
import '../../../core/seed/prng.dart';

/// Emplacement d'une tuile, en demi-tuiles (x, y) et en étage (z).
class TileSlot {
  const TileSlot(this.x, this.y, this.z);

  final int x, y, z;
}

class MahjongTile {
  const MahjongTile({required this.id, required this.slot, required this.face});

  final int id;
  final TileSlot slot;

  /// 0-8 cercles, 9-17 bambous, 18-26 caractères, 27-30 vents, 31-33 dragons.
  final int face;
}

/// Un tapis roulant : une rangée de tuiles qui glisse d'un cran à chaque
/// paire retirée.
class Belt {
  const Belt({required this.tiles, required this.toRight});

  /// Tuiles de la rangée, de gauche à droite.
  final List<int> tiles;
  final bool toRight;
}

class MahjongPuzzle {
  const MahjongPuzzle({required this.tiles, this.belts = const []});

  final List<MahjongTile> tiles;
  final List<Belt> belts;
}

const faceCount = 34;

/// Dispositions, décrites en tuiles entières (les 0.5 décalent d'une demi-tuile).
abstract final class MahjongLayouts {
  static List<TileSlot> byId(String id) => switch (id) {
    'pyramid' => pyramid(),
    'cross' => cross(),
    'hexagon' => hexagon(),
    'letterH' => letterH(),
    'islands' => islands(),
    _ => classic(),
  };

  static void _rect(
    List<TileSlot> out,
    int z,
    double x,
    double y,
    int w,
    int h,
  ) {
    for (var r = 0; r < h; r++) {
      for (var c = 0; c < w; c++) {
        out.add(TileSlot(((x + c) * 2).round(), ((y + r) * 2).round(), z));
      }
    }
  }

  // Dispositions volontairement petites (20 à 40 tuiles, 6 colonnes au plus) :
  // les tuiles restent grosses, lisibles et faciles à viser du doigt.

  static List<TileSlot> classic() {
    final s = <TileSlot>[];
    _rect(s, 0, 1, 0, 4, 1);
    _rect(s, 0, 0, 1, 6, 3);
    _rect(s, 0, 1, 4, 4, 1);
    _rect(s, 1, 1, 1, 4, 3);
    _rect(s, 2, 2, 1.5, 2, 2);
    return s;
  }

  static List<TileSlot> cross() {
    final s = <TileSlot>[];
    _rect(s, 0, 1, 0, 3, 1);
    _rect(s, 0, 0, 1, 5, 3);
    _rect(s, 0, 1, 4, 3, 1);
    _rect(s, 1, 1, 1, 3, 3);
    _rect(s, 2, 1.5, 2, 2, 1);
    return s;
  }

  static List<TileSlot> pyramid() {
    final s = <TileSlot>[];
    _rect(s, 0, 0, 0, 5, 4);
    _rect(s, 1, 1, 1, 3, 2);
    _rect(s, 2, 1.5, 1.5, 2, 1);
    return s;
  }

  static List<TileSlot> hexagon() {
    final s = <TileSlot>[];
    const widths = [3, 5, 5, 3];
    for (var r = 0; r < widths.length; r++) {
      _rect(s, 0, (5 - widths[r]) / 2, r.toDouble(), widths[r], 1);
    }
    _rect(s, 1, 1, 1, 3, 2);
    _rect(s, 2, 1.5, 1.5, 2, 1);
    return s;
  }

  static List<TileSlot> letterH() {
    final s = <TileSlot>[];
    _rect(s, 0, 0, 0, 2, 4);
    _rect(s, 0, 4, 0, 2, 4);
    _rect(s, 0, 2, 1.5, 2, 1);
    _rect(s, 1, 0, 1, 2, 2);
    _rect(s, 1, 4, 1, 2, 2);
    _rect(s, 2, 0, 1.5, 2, 1);
    _rect(s, 2, 4, 1.5, 2, 1);
    return s;
  }

  static List<TileSlot> islands() {
    final s = <TileSlot>[];
    for (final x in [0.0, 3.0]) {
      _rect(s, 0, x, 0, 2, 4);
      _rect(s, 1, x, 1, 2, 2);
      _rect(s, 2, x + 0.5, 1.5, 1, 1);
    }
    return s;
  }
}

abstract final class MahjongEngine {
  static MahjongPuzzle generate(GameSession session) {
    final rng = Prng(session.seed);
    var slots = MahjongLayouts.byId(session.variant);
    // La difficulté détermine le nombre d'étages : moins d'étages, moins de
    // tuiles et un plateau plus simple.
    final maxZ = switch (session.difficulty) {
      Difficulty.easy => 1,
      Difficulty.medium => 2,
      _ => 3,
    };
    slots = [
      for (final s in slots)
        if (s.z <= maxZ) s,
    ];
    if (slots.length.isOdd) slots = slots.sublist(0, slots.length - 1);
    final faces = _facePairs(slots.length ~/ 2, rng);
    final assigned = assignSolvable(slots, faces, rng);
    if (assigned == null) throw StateError('Aucun plateau solvable trouvé');
    return MahjongPuzzle(
      tiles: [
        for (var i = 0; i < slots.length; i++)
          MahjongTile(id: i, slot: slots[i], face: assigned[i]),
      ],
      belts: session.twist == 'belts' ? beltsFor(slots) : const [],
    );
  }

  /// Tapis roulants : la rangée du haut file à droite, celle du bas à gauche.
  /// On ne prend que des tuiles au sol que rien ne recouvre.
  static List<Belt> beltsFor(List<TileSlot> slots) {
    final ground = [
      for (var i = 0; i < slots.length; i++)
        if (slots[i].z == 0 && !_covered(slots, i)) i,
    ];
    if (ground.isEmpty) return const [];
    final ys = ground.map((i) => slots[i].y);
    final top = ys.reduce(math.min), bottom = ys.reduce(math.max);
    List<int> row(int y) => [
      for (final i in ground)
        if (slots[i].y == y) i,
    ]..sort((a, b) => slots[a].x - slots[b].x);
    return [
      if (row(top).length >= 3) Belt(tiles: row(top), toRight: true),
      if (bottom != top && row(bottom).length >= 3)
        Belt(tiles: row(bottom), toRight: false),
    ];
  }

  static bool _covered(List<TileSlot> slots, int i) {
    final t = slots[i];
    for (final o in slots) {
      if (o.z == t.z + 1 && (o.x - t.x).abs() < 2 && (o.y - t.y).abs() < 2) {
        return true;
      }
    }
    return false;
  }

  /// Une face par paire, en faisant le tour des 34 faces (dans un ordre
  /// aléatoire) avant d'en répéter une : toutes les faces apparaissent dès que
  /// le plateau a au moins 34 paires.
  static List<int> _facePairs(int pairs, Prng rng) {
    final order = rng.shuffled(List.generate(faceCount, (i) => i));
    final faces = [for (var i = 0; i < pairs; i++) order[i % faceCount]];
    rng.shuffle(faces);
    return faces;
  }

  /// Attribue les faces en simulant une partie à l'envers : on retire deux
  /// tuiles libres à la fois et on leur donne la même face. Le plateau
  /// obtenu a donc au moins une solution.
  ///
  /// Avec [release], quand moins de deux tuiles sont libres, toutes celles qui
  /// restent le deviennent (voir `MahjongController.released`) : le résultat
  /// n'est alors jamais `null`.
  static List<int>? assignSolvable(
    List<TileSlot> slots,
    List<int> pairFaces,
    Prng rng, {
    bool release = false,
  }) {
    for (var attempt = 0; attempt < 300; attempt++) {
      final result = List<int>.filled(slots.length, -1);
      final present = List<bool>.filled(slots.length, true);
      var ok = true;
      for (final face in pairFaces) {
        var free = freeTiles(slots, present);
        if (release && free.length < 2) {
          free = [
            for (var i = 0; i < slots.length; i++)
              if (present[i]) i,
          ];
        }
        if (free.length < 2) {
          ok = false;
          break;
        }
        rng.shuffle(free);
        for (final i in free.take(2)) {
          result[i] = face;
          present[i] = false;
        }
      }
      if (ok) return result;
    }
    return null;
  }

  /// Tuiles encore en jeu et libres.
  static List<int> freeTiles(List<TileSlot> slots, List<bool> present) => [
    for (var i = 0; i < slots.length; i++)
      if (present[i] && isFree(slots, present, i)) i,
  ];

  /// Libre : rien au-dessus, et un flanc gauche ou droit dégagé.
  static bool isFree(List<TileSlot> slots, List<bool> present, int i) {
    final t = slots[i];
    var left = false, right = false;
    for (var j = 0; j < slots.length; j++) {
      if (j == i || !present[j]) continue;
      final o = slots[j];
      final overlapY = (o.y - t.y).abs() < 2;
      if (o.z == t.z + 1 && (o.x - t.x).abs() < 2 && overlapY) return false;
      if (o.z == t.z && overlapY) {
        if (o.x == t.x - 2) left = true;
        if (o.x == t.x + 2) right = true;
      }
    }
    return !(left && right);
  }
}
