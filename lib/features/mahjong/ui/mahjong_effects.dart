import 'dart:math' as math;

import '../../../core/widgets/effects_clock.dart';
import '../engine/mahjong_engine.dart';
import '../state/mahjong_controller.dart';

/// Délai (et étalement) d'apparition du plateau, en secondes.
const mahjongIntroDelay = 0.5;

/// Durée d'apparition d'une tuile.
const mahjongIntroDur = 0.45;

/// Durée de disparition d'une paire.
const mahjongRemoveDur = 0.5;

/// Durée de l'erreur douce (oscillation d'une tuile bloquée).
const mahjongErrorDur = 0.42;

/// Durée du glissement des tapis roulants.
const mahjongBeltDur = 0.32;

/// Période de la respiration de l'indice.
const mahjongHintPeriod = 1.6;

/// Une paire en train de disparaître.
class MahjongRemoval {
  MahjongRemoval(this.tile, this.toward, this.start);

  final int tile;

  /// Tuile partenaire, vers laquelle celle-ci se rapproche en s'effaçant.
  final int toward;

  /// Date de départ, sur l'horloge maîtresse.
  final double start;
}

/// Dates des effets du plateau Mahjong, sur l'horloge maîtresse [clock].
///
/// Le peintre relit ces dates à chaque image (via [EffectsClock.phase]) :
/// aucune valeur n'est figée à sa construction. Le soulèvement des tuiles
/// sélectionnées est lissé image par image ([step]).
class MahjongEffects {
  MahjongEffects(this.clock, this.c);

  final EffectsClock clock;
  final MahjongController c;

  /// Emplacements des tuiles (calculés une seule fois).
  late final List<TileSlot> slots = c.slots;

  /// Ordre de peinture, du fond vers le dessus (calculé une seule fois).
  late final List<int> order = () {
    final list = List.generate(slots.length, (i) => i)
      ..sort((a, b) {
        final sa = slots[a], sb = slots[b];
        if (sa.z != sb.z) return sa.z - sb.z;
        if (sa.y != sb.y) return sa.y - sb.y;
        return sa.x - sb.x;
      });
    return list;
  }();

  /// Rang d'apparition (0..1) de chaque tuile : du bas vers le haut.
  late final List<double> introRank = () {
    final rank = List.filled(order.length, 0.0);
    for (var k = 0; k < order.length; k++) {
      rank[order[k]] = k / order.length;
    }
    return rank;
  }();

  /// Début de l'apparition (`null` : pas d'apparition à jouer).
  double? introAt;
  double introSpan = mahjongIntroDelay;

  /// Début du dernier glissement des tapis.
  double? beltAt;

  /// Dernière tuile bloquée touchée, et date du contact.
  int? errorTile;
  double? errorAt;

  final List<MahjongRemoval> removals = [];

  /// Soulèvement lissé (0..1) des tuiles sélectionnées.
  final Map<int, double> level = {};
  double _last = 0;

  double get _introDur =>
      introSpan == mahjongIntroDelay ? mahjongIntroDur : mahjongIntroDur * 0.6;

  /// Lance l'apparition du plateau (plus courte après un mélange).
  void intro({bool quick = false}) {
    if (!clock.enabled) return;
    final at = clock.now;
    introAt = at;
    introSpan = quick ? mahjongIntroDelay * 0.4 : mahjongIntroDelay;
    clock.schedule(at + introSpan + _introDur);
  }

  /// Avancement (0..1) de l'apparition de la tuile [i] ; 1 en mode réduit.
  double introProgress(int i) {
    final at = introAt;
    final start = at == null ? null : at + introRank[i] * introSpan;
    return clock.phase(start, _introDur);
  }

  void remove(List<int> pair) {
    if (!clock.enabled || pair.length < 2) return;
    final at = clock.now;
    removals
      ..add(MahjongRemoval(pair[0], pair[1], at))
      ..add(MahjongRemoval(pair[1], pair[0], at));
    clock.schedule(at + mahjongRemoveDur + 0.02);
  }

  void error(int? tile) {
    if (!clock.enabled || tile == null) return;
    errorTile = tile;
    errorAt = clock.now;
    clock.schedule(errorAt! + mahjongErrorDur + 0.02);
  }

  void belt() {
    if (!clock.enabled) return;
    final at = clock.now;
    beltAt = at;
    clock.schedule(at + mahjongBeltDur + 0.02);
  }

  /// Avancement (0..1) du glissement des tapis ; 1 au repos.
  double beltPhase() => clock.phase(beltAt, mahjongBeltDur);

  /// Avancement (0..1) de l'erreur si elle concerne la tuile [i], sinon 1.
  double errorPhase(int i) =>
      errorTile == i ? clock.phase(errorAt, mahjongErrorDur) : 1;

  /// Respiration (0..1) de l'indice ; 0,5 si les animations sont coupées.
  double hintBreath() => clock.enabled
      ? 0.5 + 0.5 * math.sin(clock.now * 2 * math.pi / mahjongHintPeriod)
      : 0.5;

  /// Soulèvement (0..1) de la tuile [i] ; final si les animations sont
  /// coupées.
  double lift(int i) =>
      clock.enabled ? (level[i] ?? 0) : (c.selected == i ? 1.0 : 0.0);

  /// Vrai tant que le soulèvement d'une tuile n'a pas atteint sa cible.
  bool get liftBusy {
    final sel = c.selected;
    if (sel != null && level[sel] != 1.0) return true;
    return level.entries.any((e) {
      final target = sel == e.key ? 1.0 : 0.0;
      return (e.value - target).abs() > 0.003;
    });
  }

  /// À appeler à chaque image de l'horloge : lisse le soulèvement et purge les
  /// paires disparues.
  void step() {
    final now = clock.now;
    final dt = math.min(now - _last, EffectsClock.maxStep);
    _last = now;
    if (!clock.enabled) return;
    // Lissage exponentiel du soulèvement des tuiles (sélection).
    final k = 1 - math.exp(-dt * 16);
    final sel = c.selected;
    if (sel != null) level.putIfAbsent(sel, () => 0);
    for (final key in level.keys.toList()) {
      final target = key == sel ? 1.0 : 0.0;
      final v = level[key]! + (target - level[key]!) * k;
      if (target == 0 && v < 0.003) {
        level.remove(key);
      } else {
        level[key] = (target - v).abs() < 0.003 ? target : v;
      }
    }
    removals.removeWhere((r) => now - r.start > mahjongRemoveDur);
  }
}
