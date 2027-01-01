import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/engine/game_controller.dart';
import '../../../core/widgets/effects_clock.dart';
import '../state/hashi_controller.dart';

/// Durée du tracé d'un trait de pont.
const hashiBridgeSeconds = 0.2;

/// Durée du remplissage vert d'une île.
const hashiGlowSeconds = 0.2;

/// Durée du trait rouge d'un refus.
const hashiFlashSeconds = 0.4;

/// Durée de la célébration, à garder sous le `winDelay` de l'écran.
const hashiWinSeconds = 1.0;

/// Période de l'indice qui respire.
const hashiBreathSeconds = 1.6;

/// Valeur qui glisse d'une valeur à une autre à partir d'une date.
class HashiFade {
  HashiFade(double v, {this.eased = false}) : from = v, to = v;

  /// Courbe easeOutCubic (tracé des ponts) au lieu d'un mouvement linéaire.
  final bool eased;

  double from;
  double to;
  double? at;
  double dur = 1;

  double value(EffectsClock clock) {
    final p = clock.phase(at, dur);
    final t = eased ? Curves.easeOutCubic.transform(p) : p;
    return from + (to - from) * t;
  }

  /// Vise [target] ; renvoie la date de fin, ou `null` si rien ne change.
  double? retarget(double target, EffectsClock clock, double perUnit) {
    if (target == to) return null;
    from = value(clock);
    to = target;
    dur = math.max(0.05, perUnit * (target - from).abs());
    at = clock.now;
    return clock.now + dur;
  }
}

/// Dates des effets du plateau Hashi, sur l'horloge maîtresse.
///
/// Le peintre relit ces dates à chaque image : aucune valeur n'est figée
/// à sa construction.
class HashiEffects {
  HashiEffects(HashiController c) {
    final d = c.degrees;
    for (final n in c.counts) {
      bridges.add(HashiFade(n.toDouble(), eased: true));
    }
    for (var i = 0; i < d.length; i++) {
      glows.add(HashiFade(d[i] == c.puzzle.islands[i].n ? 1 : 0));
    }
    _seenRefusals = c.refusals;
    _wonSeen = c.status == GameStatus.won;
  }

  /// Ponts affichés (0..2, fractionnaire pendant le tracé), par arête.
  final List<HashiFade> bridges = [];

  /// Remplissage vert de chaque île (0..1).
  final List<HashiFade> glows = [];

  int _seenRefusals = 0;
  bool _wonSeen = false;

  /// Date et arête du dernier refus.
  double? flashAt;
  int? flashEdge;

  /// Début de la célébration.
  double? wonAt;

  /// Intensité (1 → 0) du trait rouge de refus.
  double flash(EffectsClock clock) {
    if (flashEdge == null) return 0;
    return 1 - clock.phase(flashAt, hashiFlashSeconds);
  }

  /// Avancement (0..1) de la célébration ; 0 tant que la partie n'est pas
  /// gagnée, 1 si elle l'était déjà à l'ouverture.
  double win(HashiController c, EffectsClock clock) {
    if (c.status != GameStatus.won) return 0;
    return clock.phase(wonAt, hashiWinSeconds);
  }

  /// Respiration de l'indice, de -1 à 1 (0 si les animations sont coupées).
  double breath(EffectsClock clock) {
    if (!clock.enabled) return 0;
    return math.sin(clock.now * 2 * math.pi / hashiBreathSeconds);
  }

  /// Relève les changements d'état du contrôleur et date les effets.
  void sync(HashiController c, EffectsClock clock) {
    var end = clock.now;
    void track(double? e) {
      if (e != null) end = math.max(end, e);
    }

    for (var e = 0; e < bridges.length; e++) {
      final target = c.counts[e].toDouble();
      track(bridges[e].retarget(target, clock, hashiBridgeSeconds));
    }
    final d = c.degrees;
    for (var i = 0; i < glows.length; i++) {
      final target = d[i] == c.puzzle.islands[i].n ? 1.0 : 0.0;
      track(glows[i].retarget(target, clock, hashiGlowSeconds));
    }
    if (c.refusals != _seenRefusals) {
      _seenRefusals = c.refusals;
      flashAt = clock.now;
      flashEdge = c.refusedEdge;
      track(clock.now + hashiFlashSeconds);
    }
    if (c.status == GameStatus.won && !_wonSeen) {
      _wonSeen = true;
      wonAt = clock.now;
      track(clock.now + hashiWinSeconds);
    }
    if (end > clock.now) clock.schedule(end);
    clock.wake();
  }
}
