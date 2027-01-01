import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/engine/game_controller.dart';
import '../../../core/widgets/effects_clock.dart';
import '../state/lights_controller.dart';

/// Dates des effets du plateau Lumières, sur l'horloge maîtresse [clock].
///
/// Les effets sont déduits des changements du [LightsController] : on compare
/// l'état des cases avant/après chaque coup (ou annulation) et on date la
/// bascule de chaque case touchée. La date peut être dans le futur : c'est la
/// vague, qui part de la case touchée, 70 ms par pas de distance.
///
/// Si les animations sont coupées, aucune date n'est posée : tout est dessiné
/// directement dans son état final.
class LightsEffects {
  LightsEffects(this.clock, this.c) : _lit = List<bool>.of(c.lit) {
    _status = c.status;
    c.addListener(_onController);
  }

  final EffectsClock clock;
  final LightsController c;

  static const stepSeconds = 0.07;
  static const toggleSeconds = 0.38;
  static const winToggleSeconds = 0.6;
  static const winStagger = 0.11;
  static const winPulseSeconds = 0.5;

  /// Date de la dernière bascule de chaque case (peut être dans le futur).
  final Map<int, double> toggleAt = {};

  /// Durée de la dernière bascule de chaque case.
  final Map<int, double> _dur = {};

  /// Luminosité (0..1) de la case au moment où sa dernière bascule démarre.
  final Map<int, double> _from = {};

  /// Début de la vague de victoire.
  double? wonAt;

  List<bool> _lit;
  GameStatus _status = GameStatus.playing;

  /// Respiration douce des cases d'un indice (0..1).
  double get hintPulse =>
      clock.enabled ? 0.5 + 0.5 * math.sin(clock.now * 2 * math.pi / 1.6) : 1;

  /// Durée de la vague de victoire pour une grille de [n] lignes.
  static double winTotal(int n) => 0.15 + winStagger * n + winPulseSeconds;

  /// Luminosité affichée (0 = éteinte, 1 = allumée) de la case [i].
  double glow(int i) {
    final target = c.lit[i] ? 1.0 : 0.0;
    final at = toggleAt[i];
    if (at == null || !clock.enabled) return target;
    final p = Curves.easeOutCubic.transform(
      clock.phase(at, _dur[i] ?? toggleSeconds),
    );
    return _from[i]! + (target - _from[i]!) * p;
  }

  /// Avancement (0..1) de la pulsation de victoire de la ligne [row].
  double winPulse(int row) {
    final at = wonAt;
    if (at == null || !clock.enabled) return 1;
    return clock.phase(at + row * winStagger, winPulseSeconds);
  }

  void _onController() {
    final lit = List<bool>.of(c.lit);
    final status = c.status;
    if (!clock.enabled) {
      _lit = lit;
      _status = status;
      clock.wake();
      return;
    }
    final n = c.size;
    final t = clock.now;
    var end = t;
    final won = status == GameStatus.won;
    final origin = c.lastPressed ?? (n * n) ~/ 2;
    final dur = won ? winToggleSeconds : toggleSeconds;
    for (var i = 0; i < lit.length; i++) {
      if (lit[i] == _lit[i]) continue;
      // Luminosité affichée juste avant le changement : une bascule en cours
      // repart d'où elle en était, sans saut.
      final from = _glowBefore(i);
      final dist = (i ~/ n - origin ~/ n).abs() + (i % n - origin % n).abs();
      final steps = won ? dist : (dist > 0 ? 1 : 0);
      final at = t + steps * stepSeconds;
      _from[i] = from;
      toggleAt[i] = at;
      _dur[i] = dur;
      end = math.max(end, at + dur);
    }
    if (won && _status != GameStatus.won) {
      wonAt = t + 0.15;
      end = math.max(end, t + winTotal(n));
    }
    _lit = lit;
    _status = status;
    if (end > t) clock.schedule(end);
    clock.wake();
  }

  /// Luminosité affichée d'une case selon l'ancien état [_lit].
  double _glowBefore(int i) {
    final target = _lit[i] ? 1.0 : 0.0;
    final at = toggleAt[i];
    if (at == null) return target;
    final from = _from[i]!;
    final p = Curves.easeOutCubic.transform(
      clock.phase(at, _dur[i] ?? toggleSeconds),
    );
    return from + (target - from) * p;
  }

  void dispose() => c.removeListener(_onController);
}
