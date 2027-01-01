import 'dart:math' as math;

import '../../../core/engine/game_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/effects_clock.dart';
import '../engine/parcels_engine.dart';
import '../state/parcels_controller.dart';

/// Une parcelle qu'on vient de retirer, le temps de son fondu de sortie.
typedef LeavingParcel = ({Parcel parcel, int tint, double start});

/// Dates des effets du plateau Parcelles, sur l'horloge maîtresse [clock], et
/// couleur de chaque parcelle posée.
///
/// Les effets sont déduits des changements du [ParcelsController] : on compare
/// les parcelles avant/après chaque coup. Si les animations sont coupées,
/// aucune date n'est posée : tout est dessiné dans son état final.
class ParcelsEffects {
  ParcelsEffects(this.clock, this.c) {
    _syncTints();
    _status = c.status;
    c.addListener(_onController);
  }

  final EffectsClock clock;
  final ParcelsController c;

  static const poseSeconds = 0.24;
  static const goneSeconds = 0.18;
  static const winPulseSeconds = 0.45;

  /// Étalement de la vague de victoire, du coin haut gauche au coin opposé.
  static const winSpread = 0.45;

  /// Durée totale de la vague : tient sous le délai de la carte de victoire.
  static const winTotal = 0.15 + winSpread + winPulseSeconds;

  /// Date de pose de chaque parcelle.
  final Map<Parcel, double> poseAt = {};

  /// Parcelles en train de disparaître.
  final List<LeavingParcel> leaving = [];

  /// Couleur (rang dans [ZenColors.regions]) de chaque parcelle posée : elle
  /// la garde tant qu'elle reste en place.
  final Map<Parcel, int> tints = {};

  /// Début de la vague de victoire.
  double? wonAt;

  /// Parcelle de l'indice affiché.
  Parcel? hinted;

  late GameStatus _status;

  /// Respiration douce de l'indice (0..1).
  double get hintPulse =>
      clock.enabled ? 0.5 + 0.5 * math.sin(clock.now * 2 * math.pi / 1.6) : 1;

  /// Pulsation (0..1) de [p] dans la vague de victoire.
  double winPulse(Parcel p) {
    if (wonAt == null || !clock.enabled) return 0;
    final far = (p.top + p.bottom + p.left + p.right) / (4 * (c.size - 1));
    final t = clock.phase(wonAt! + far * winSpread, winPulseSeconds);
    return math.sin(math.pi * t);
  }

  /// Donne une couleur aux nouvelles parcelles, différente de leurs voisines.
  void _syncTints() {
    final placed = c.placed;
    final present = placed.toSet();
    tints.removeWhere((p, _) => !present.contains(p));
    final count = ZenColors.regions.length;
    for (final p in placed) {
      if (tints.containsKey(p)) continue;
      final near = List.filled(count, 0);
      for (final e in tints.entries) {
        if (e.key.borders(p)) near[e.value]++;
      }
      // Point de départ propre à la parcelle, pour varier les couleurs.
      final first = (p.top * 3 + p.left * 7) % count;
      var best = first;
      for (var k = 1; k < count && near[best] > 0; k++) {
        final t = (first + k) % count;
        if (near[t] < near[best]) best = t;
      }
      tints[p] = best;
    }
  }

  void _onController() {
    final cells = c.hint?.cells ?? const <int>[];
    hinted = cells.isEmpty
        ? null
        : Parcel.between(cells.first, cells.last, c.size);
    final before = Map.of(tints);
    _syncTints();
    if (!clock.enabled) {
      _status = c.status;
      return;
    }
    final t = clock.now;
    var end = t;

    leaving.removeWhere((l) => l.start + goneSeconds <= t);
    for (final MapEntry(key: p, value: tint) in before.entries) {
      if (tints.containsKey(p)) continue;
      poseAt.remove(p);
      leaving.add((parcel: p, tint: tint, start: t));
      end = math.max(end, t + goneSeconds);
    }
    for (final p in tints.keys) {
      if (before.containsKey(p)) continue;
      poseAt[p] = t;
      end = math.max(end, t + poseSeconds);
    }
    if (c.status == GameStatus.won && _status != GameStatus.won) {
      wonAt = t + 0.15;
      end = math.max(end, t + winTotal);
    }
    _status = c.status;
    if (end > t) clock.schedule(end);
    clock.wake();
  }

  void dispose() => c.removeListener(_onController);
}
