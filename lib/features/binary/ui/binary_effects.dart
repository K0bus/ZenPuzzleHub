import 'dart:math' as math;

import '../../../core/engine/game_controller.dart';
import '../../../core/widgets/effects_clock.dart';
import '../state/binary_controller.dart';

/// Dates des effets du plateau Binaire, sur l'horloge maîtresse [clock].
///
/// Les effets sont déduits des changements du [BinaryController] : on compare
/// l'état avant/après chaque coup et on date chaque nouveauté. Le peintre
/// relit ces dates à chaque image (via [EffectsClock.phase]).
///
/// Si les animations sont coupées, aucune date n'est posée : tout est dessiné
/// directement dans son état final.
class BinaryEffects {
  BinaryEffects(this.clock, this.c) {
    _snapshot();
    c.addListener(_onController);
  }

  final EffectsClock clock;
  final BinaryController c;

  static const popSeconds = 0.26;
  static const conflictSeconds = 0.4;
  static const winSeconds = 1.0;

  /// Date de pose du dernier symbole de chaque case.
  final Map<int, double> setAt = {};

  /// Date de retrait et ancien symbole des cases qui viennent de changer.
  final Map<int, double> goneAt = {};
  final Map<int, int> goneValue = {};

  /// Date d'apparition du conflit de chaque case.
  final Map<int, double> conflictAt = {};

  /// Début de la vague de victoire.
  double? wonAt;

  /// Cases de l'indice affiché.
  Set<int> hinted = const {};

  List<int> _cells = const [];
  Set<int> _conflicts = const {};
  GameStatus _status = GameStatus.playing;

  /// Respiration douce des cases d'un indice (0..1).
  double get hintPulse =>
      clock.enabled ? 0.5 + 0.5 * math.sin(clock.now * 2 * math.pi / 1.6) : 1;

  void _snapshot() {
    _cells = List.of(c.cells);
    _conflicts = Set.of(c.conflicts);
    _status = c.status;
    hinted = c.hint?.cells.toSet() ?? const {};
  }

  void _onController() {
    if (!clock.enabled) {
      _snapshot();
      return;
    }
    final t = clock.now;
    var end = t;
    goneAt.removeWhere((_, s) => s + popSeconds < t);
    goneValue.removeWhere((i, _) => !goneAt.containsKey(i));
    for (var i = 0; i < c.cells.length; i++) {
      final v = c.cells[i], before = _cells[i];
      if (v != before) {
        if (before != 0) {
          goneAt[i] = t;
          goneValue[i] = before;
        } else {
          goneAt.remove(i);
          goneValue.remove(i);
        }
        if (v != 0) setAt[i] = t;
        end = math.max(end, t + popSeconds);
      }
      if (c.conflicts.contains(i) && !_conflicts.contains(i)) {
        conflictAt[i] = t;
        end = math.max(end, t + conflictSeconds);
      }
    }
    if (c.status == GameStatus.won && _status != GameStatus.won) {
      wonAt = t;
      end = math.max(end, t + winSeconds);
    }
    _snapshot();
    if (end > t) clock.schedule(end);
    clock.wake();
  }

  void dispose() => c.removeListener(_onController);
}
