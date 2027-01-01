import 'dart:math' as math;

import '../../../core/engine/game_controller.dart';
import '../../../core/widgets/effects_clock.dart';
import '../state/tents_controller.dart';

/// Dates des effets du plateau Tentes, sur l'horloge maîtresse [clock].
///
/// Les effets sont déduits des changements du [TentsController] : on compare
/// l'état avant/après chaque coup et on date chaque nouveauté. Le peintre
/// relit ces dates à chaque image (via [EffectsClock.phase]).
///
/// Si les animations sont coupées, aucune date n'est posée : tout est dessiné
/// directement dans son état final.
class TentsEffects {
  TentsEffects(this.clock, this.c) {
    _snapshot();
    c.addListener(_onController);
  }

  final EffectsClock clock;
  final TentsController c;

  static const poseSeconds = 0.26;
  static const shakeSeconds = 0.4;
  static const haloSeconds = 0.5;
  static const winPulseSeconds = 0.4;

  /// Écart de la vague de victoire entre deux lignes : 0,11 s, resserré sur
  /// les grandes grilles pour que la vague tienne sous le délai de victoire.
  static double winStagger(int n) => math.min(0.11, 0.55 / n);

  /// Durée de la vague de victoire pour une grille de [n] lignes.
  static double winTotal(int n) => 0.15 + winStagger(n) * n + winPulseSeconds;

  /// Date de pose de la dernière tente / herbe de chaque case.
  final Map<int, double> tentAt = {};
  final Map<int, double> grassAt = {};

  /// Date de retrait de la dernière marque de chaque case, et sa nature.
  final Map<int, double> goneAt = {};
  final Map<int, TentMark> goneMark = {};

  /// Date à laquelle chaque tente est entrée en conflit (tremblement).
  final Map<int, double> shakeAt = {};

  /// Date du dernier changement d'état de chaque compteur : lignes 0..n-1,
  /// colonnes n..2n-1.
  final Map<int, double> countAt = {};

  /// Date à laquelle chaque compteur est devenu satisfait (halo).
  final Map<int, double> haloAt = {};

  /// Début de la vague de victoire.
  double? wonAt;

  /// Cases de l'indice affiché.
  Set<int> hinted = const {};

  late List<TentMark> _marks;
  Set<int> _conflicts = {};
  Set<int> _done = {};
  GameStatus _status = GameStatus.playing;

  /// Respiration douce des cases d'un indice (0..1).
  double get hintPulse =>
      clock.enabled ? 0.5 + 0.5 * math.sin(clock.now * 2 * math.pi / 1.6) : 1;

  Set<int> _conflictCells() => {
    for (final t in c.tents)
      if (c.hasConflict(t)) t,
  };

  /// Compteurs atteints : lignes 0..n-1, colonnes n..2n-1.
  Set<int> _doneCounts() => {
    for (var i = 0; i < c.size; i++)
      if (c.rowDone(i)) i,
    for (var i = 0; i < c.size; i++)
      if (c.colDone(i)) c.size + i,
  };

  void _snapshot() {
    _marks = List.of(c.marks);
    _conflicts = _conflictCells();
    _done = _doneCounts();
    _status = c.status;
  }

  void _onController() {
    hinted = c.hint?.cells.toSet() ?? const {};
    if (!clock.enabled) {
      _snapshot();
      return;
    }
    final t = clock.now;
    var end = t;

    for (var i = 0; i < _marks.length; i++) {
      final prev = _marks[i], cur = c.marks[i];
      if (prev == cur) continue;
      if (prev != TentMark.none) {
        goneAt[i] = t;
        goneMark[i] = prev;
      }
      if (cur == TentMark.tent) tentAt[i] = t;
      if (cur == TentMark.grass) grassAt[i] = t;
      end = math.max(end, t + poseSeconds);
    }

    final conflicts = _conflictCells();
    for (final i in conflicts.difference(_conflicts)) {
      shakeAt[i] = t;
      end = math.max(end, t + shakeSeconds);
    }

    final done = _doneCounts();
    for (final k in done.difference(_done)) {
      countAt[k] = t;
      haloAt[k] = t;
      end = math.max(end, t + haloSeconds);
    }
    for (final k in _done.difference(done)) {
      countAt[k] = t;
      end = math.max(end, t + poseSeconds);
    }

    if (c.status == GameStatus.won && _status != GameStatus.won) {
      wonAt = t + 0.15;
      end = math.max(end, t + winTotal(c.size));
    }

    _snapshot();
    if (end > t) clock.schedule(end);
    clock.wake();
  }

  void dispose() => c.removeListener(_onController);
}
