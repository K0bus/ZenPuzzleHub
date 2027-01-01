import 'dart:math' as math;

import '../../../core/engine/game_controller.dart';
import '../../../core/widgets/effects_clock.dart';
import '../state/sudoku_controller.dart';

/// Dates des effets du plateau Sudoku, sur l'horloge maîtresse [clock].
///
/// Les effets sont déduits des changements du [SudokuController] : on compare
/// l'état avant/après chaque coup et on date chaque nouveauté. Le peintre
/// relit ces dates à chaque image (via [EffectsClock.phase]).
///
/// Si les animations sont coupées, aucune date n'est posée : tout est dessiné
/// directement dans son état final.
class SudokuEffects {
  SudokuEffects(this.clock, this.c) {
    _snapshot();
    c.addListener(_onController);
  }

  final EffectsClock clock;
  final SudokuController c;

  static const introSeconds = 0.75;
  static const popSeconds = 0.34;
  static const errorSeconds = 0.46;
  static const haloSeconds = 0.45;
  static const sweepSeconds = 0.4;
  static const landDelay = 0.12;
  static const winStagger = 0.11;
  static const winPulseSeconds = 0.45;

  /// Durée de la vague de victoire pour une grille de [n] lignes.
  static double winTotal(int n) => 0.15 + winStagger * n + winPulseSeconds;

  /// Début de l'apparition du plateau.
  double? introAt;

  /// Date de pose du dernier chiffre de chaque case.
  final Map<int, double> popAt = {};

  /// Date de la dernière erreur.
  double? errorAt;

  /// Date de complétion de chaque groupe (index dans `c.units`).
  final Map<int, double> doneAt = {};

  /// Début de la vague de victoire.
  double? wonAt;

  /// Cases de l'indice affiché.
  Set<int> hinted = const {};

  int _placeSeq = 0;
  int _errorSeq = 0;
  Set<int> _done = {};
  GameStatus _status = GameStatus.playing;

  /// Respiration douce des cases d'un indice (0..1).
  double get hintPulse =>
      clock.enabled ? 0.5 + 0.5 * math.sin(clock.now * 2 * math.pi / 1.6) : 1;

  /// Lance l'apparition du plateau (nouvelle partie).
  void startIntro() {
    if (!clock.enabled) return;
    introAt = clock.now;
    clock.schedule(clock.now + introSeconds + 0.05);
  }

  void _snapshot() {
    _placeSeq = c.placeSeq;
    _errorSeq = c.errorSeq;
    _done = _doneGroups();
    _status = c.status;
  }

  /// Groupes (lignes, colonnes, zones...) dont toutes les cases sont remplies.
  Set<int> _doneGroups() => {
    for (var u = 0; u < c.units.length; u++)
      if (c.units[u].cells.every((i) => c.values[i] != 0)) u,
  };

  void _onController() {
    hinted = c.hint?.cells.toSet() ?? const {};
    if (!clock.enabled) {
      _snapshot();
      return;
    }
    final t = clock.now;
    var end = t;

    if (c.placeSeq != _placeSeq) {
      final i = c.lastPlaced;
      if (i != null) {
        popAt[i] = t;
        end = math.max(end, t + popSeconds);
      }
    }
    if (c.errorSeq != _errorSeq && c.errorCell != null) {
      errorAt = t;
      end = math.max(end, t + errorSeconds);
    }

    // Groupes qui viennent d'être complétés. À la dernière pose, la victoire
    // prend le relais.
    final done = _doneGroups();
    final won = c.status == GameStatus.won;
    if (!won) {
      doneAt.removeWhere((_, s) => s + sweepSeconds + haloSeconds < t);
      for (final u in done.difference(_done)) {
        doneAt[u] = t + landDelay;
        end = math.max(end, t + landDelay + sweepSeconds + haloSeconds);
      }
    }
    if (won && _status != GameStatus.won) {
      wonAt = t + 0.15;
      end = math.max(end, t + winTotal(c.size));
    }

    _placeSeq = c.placeSeq;
    _errorSeq = c.errorSeq;
    _done = done;
    _status = c.status;
    if (end > t) clock.schedule(end);
    clock.wake();
  }

  void dispose() => c.removeListener(_onController);
}
