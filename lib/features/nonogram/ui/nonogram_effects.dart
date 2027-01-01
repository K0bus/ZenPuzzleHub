import 'dart:math' as math;

import '../../../core/engine/game_controller.dart';
import '../../../core/widgets/effects_clock.dart';
import '../state/nonogram_controller.dart';

/// Durée du remplissage ou de la croix d'une case.
const nonogramMarkSeconds = 0.18;

/// Durée de la révélation de l'image, à garder sous le `winDelay` de l'écran.
const nonogramWinSeconds = 2.0;

/// Période de l'indice qui respire.
const nonogramBreathSeconds = 1.6;

/// Valeur qui glisse linéairement d'une valeur à une autre depuis une date.
class NonoFade {
  NonoFade(double v) : from = v, to = v;

  double from;
  double to;
  double? at;
  double dur = 1;

  double value(EffectsClock clock) {
    final p = clock.phase(at, dur);
    return from + (to - from) * p;
  }

  /// Vise [target] ; renvoie la date de fin, ou `null` si rien ne change.
  double? retarget(double target, EffectsClock clock) {
    if (target == to) return null;
    from = value(clock);
    to = target;
    dur = math.max(0.04, nonogramMarkSeconds * (target - from).abs());
    at = clock.now;
    return clock.now + dur;
  }
}

/// Dates des effets de la grille Nonogram, sur l'horloge maîtresse.
///
/// Le peintre relit ces dates à chaque image : aucune valeur n'est figée
/// à sa construction.
class NonogramEffects {
  NonogramEffects(NonogramController c) {
    for (final m in c.marks) {
      fill.add(NonoFade(m == NonoMark.filled ? 1 : 0));
      cross.add(NonoFade(m == NonoMark.crossed ? 1 : 0));
    }
    _wonSeen = c.status == GameStatus.won;
  }

  /// Remplissage (0..1) de chaque case.
  final List<NonoFade> fill = [];

  /// Croix (0..1) de chaque case.
  final List<NonoFade> cross = [];

  bool _wonSeen = false;

  /// Début de la révélation de l'image.
  double? wonAt;

  /// Avancement (0..1) de la révélation ; 0 tant que la partie n'est pas
  /// gagnée, 1 si elle l'était déjà à l'ouverture.
  double win(NonogramController c, EffectsClock clock) {
    if (c.status != GameStatus.won) return 0;
    return clock.phase(wonAt, nonogramWinSeconds);
  }

  /// Respiration de l'indice, de -1 à 1 (0 si les animations sont coupées).
  double breath(EffectsClock clock) {
    if (!clock.enabled) return 0;
    return math.sin(clock.now * 2 * math.pi / nonogramBreathSeconds);
  }

  /// Relève les changements d'état du contrôleur et date les effets.
  void sync(NonogramController c, EffectsClock clock) {
    var end = clock.now;
    for (var i = 0; i < fill.length; i++) {
      final m = c.marks[i];
      final f = fill[i].retarget(m == NonoMark.filled ? 1 : 0, clock);
      final x = cross[i].retarget(m == NonoMark.crossed ? 1 : 0, clock);
      if (f != null) end = math.max(end, f);
      if (x != null) end = math.max(end, x);
    }
    if (c.status == GameStatus.won && !_wonSeen) {
      _wonSeen = true;
      wonAt = clock.now;
      end = math.max(end, clock.now + nonogramWinSeconds);
    }
    if (end > clock.now) clock.schedule(end);
    clock.wake();
  }
}
