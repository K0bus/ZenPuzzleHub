import 'dart:math' as math;

import '../../../core/widgets/effects_clock.dart';

/// Dates des effets du plateau Flèches, sur l'horloge maîtresse [clock].
///
/// Le peintre relit ces dates à chaque image (via [EffectsClock.phase]) :
/// aucune valeur n'est figée à sa construction. Si les animations sont
/// coupées, [EffectsClock.phase] vaut 1 : les flèches disparaissent d'un coup
/// et rien ne tremble.
class ArrowsEffects {
  ArrowsEffects(this.clock, this.size);

  final EffectsClock clock;

  /// Côté de la grille (la sortie dure un peu plus longtemps sur les grandes).
  final int size;

  static const shakeSeconds = 0.36;
  static const pulseSeconds = 0.45;
  static const _waveSpread = 0.45;

  /// Date de sortie de chaque flèche retirée.
  final Map<int, double> leaveAt = {};

  /// Date du dernier refus (la flèche bloquée tremble).
  double? blockedAt;

  /// Début de la vague de victoire sur les points du plateau.
  double? wonAt;

  /// Cases de l'indice affiché.
  Set<int> hinted = const {};

  /// Durée de la sortie d'une flèche.
  double get leaveSeconds => 0.42 + 0.03 * size;

  /// Avancement de la sortie de la flèche [id] ; `null` si elle n'est pas en
  /// train de sortir.
  double? leavePhase(int id) {
    final start = leaveAt[id];
    return start == null ? null : clock.phase(start, leaveSeconds);
  }

  /// Avancement du tremblement de refus (1 : au repos).
  double get shakePhase => clock.phase(blockedAt, shakeSeconds);

  /// Respiration douce des flèches d'un indice (0..1).
  double get hintPulse =>
      clock.enabled ? 0.5 + 0.5 * math.sin(clock.now * 2 * math.pi / 1.6) : 1;

  bool get winning => wonAt != null && clock.enabled;

  /// Pulsation (0..1) du point de la case [cell] pendant la vague de victoire,
  /// qui part du coin haut-gauche.
  double winPulse(int cell) {
    final start = wonAt;
    if (start == null || !clock.enabled) return 0;
    final n = size;
    final diag = (cell ~/ n + cell % n) / math.max(1, 2 * n - 2);
    final local = (clock.now - start - diag * _waveSpread) / pulseSeconds;
    return local <= 0 || local >= 1 ? 0 : math.sin(math.pi * local);
  }

  /// La flèche [id] vient d'être retirée : elle glisse hors du plateau.
  void leave(int id) {
    if (!clock.enabled) return;
    leaveAt[id] = clock.now;
    clock.schedule(clock.now + leaveSeconds + 0.02);
  }

  /// Une flèche bloquée vient d'être touchée : elle tremble.
  void block() {
    if (!clock.enabled) return;
    blockedAt = clock.now;
    clock.schedule(clock.now + shakeSeconds + 0.02);
  }

  /// Vague sur les points du plateau, juste après la dernière sortie.
  void win() {
    if (!clock.enabled) return;
    wonAt = clock.now + 0.2;
    clock.schedule(wonAt! + _waveSpread + pulseSeconds + 0.05);
  }
}
