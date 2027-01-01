import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/engine/game_controller.dart';
import '../../../core/widgets/effects_clock.dart';
import '../state/colorsort_controller.dart';

/// Un versement en cours d'animation (la source peut être l'arrivée d'un
/// coup annulé).
typedef PourVisual = ({int src, int dst, int count, int color});

/// Animations du plateau Tri de tubes (modèle du jeu Rois).
///
/// Les effets sont déduits des changements du [ColorSortController] et datés
/// sur l'[EffectsClock] : versement ([pourAt]), levée de chaque tube, vague
/// de victoire ([winAt]). Le peintre relit ces dates à chaque image, sans
/// valeur figée. Si les animations sont coupées, [EffectsClock.phase] vaut 1 :
/// tout est dessiné directement dans son état final.
class ColorSortEffects {
  ColorSortEffects(this.c, this.clock) {
    _serial = c.pourSerial;
    _retarget();
    c.addListener(_onController);
    clock.addListener(_onClock);
  }

  final ColorSortController c;
  final EffectsClock clock;

  /// Appuis reçus pendant un versement : rejoués dans l'ordre une fois le
  /// liquide posé, pour que l'animation ne saute jamais.
  final List<int> queue = [];
  static const maxQueued = 3;

  static const liftDuration = 0.18;
  static const winDuration = 2.2;

  /// Durée du versement de [count] unités (0,9 s au plus).
  static double pourDuration(int count) => math.min(0.9, 0.34 + 0.1 * count);

  int _serial = 0;
  PourVisual? _pour;
  double? _pourAt;
  double _pourDur = 0.5;

  /// Début de la vague de victoire (après le dernier versement).
  double? winAt;

  final List<double> _liftFrom = [];
  final List<double> _liftTo = [];
  final List<double?> _liftAt = [];

  /// Versement en cours, ou null s'il est posé (ou animations coupées).
  PourVisual? get pour => pourT < 1 ? _pour : null;

  /// Avancement (0..1) du versement courant ; 1 s'il n'y en a pas.
  double get pourT => _pour == null ? 1 : clock.phase(_pourAt, _pourDur);

  /// Avancement (0..1) de la vague de victoire ; 0 tant que la partie dure.
  double get winT => winAt == null ? 0 : clock.phase(winAt, winDuration);

  bool get busy => pour != null;

  /// Hauteur de levée (0..1) du tube [i], adoucie entre deux cibles.
  double lift(int i) {
    if (i >= _liftTo.length) return 0;
    final k = Curves.easeOutCubic.transform(
      clock.phase(_liftAt[i], liftDuration),
    );
    return _liftFrom[i] + (_liftTo[i] - _liftFrom[i]) * k;
  }

  /// Appui sur le tube [i] : mis en file si un versement est en cours.
  void tap(int i) {
    if (i < 0 || i >= c.tubes.length) return;
    if (busy) {
      if (queue.length < maxQueued) {
        queue.add(i);
      } else {
        // File pleine : le dernier appui remplace le précédent.
        queue[queue.length - 1] = i;
      }
      return;
    }
    c.tap(i);
  }

  /// Rejoue les appuis en attente, jusqu'au prochain versement.
  void _drain() {
    while (queue.isNotEmpty && !busy && !c.isOver) {
      final i = queue.removeAt(0);
      if (i < c.tubes.length) c.tap(i);
    }
    if (c.isOver) queue.clear();
  }

  double _target(int i) => c.selected == i || pour?.src == i ? 1.0 : 0.0;

  void _retarget() {
    while (_liftTo.length < c.tubes.length) {
      _liftFrom.add(0);
      _liftTo.add(0);
      _liftAt.add(null);
    }
    for (var i = 0; i < _liftTo.length; i++) {
      final to = _target(i);
      if (to == _liftTo[i]) continue;
      _liftFrom[i] = lift(i);
      _liftTo[i] = to;
      _liftAt[i] = clock.now;
      clock.schedule(clock.now + liftDuration);
    }
  }

  void _onController() {
    if (c.pourSerial != _serial) {
      _serial = c.pourSerial;
      final p = c.lastPour!;
      final undo = c.lastWasUndo;
      _pour = (
        src: undo ? p.to : p.from,
        dst: undo ? p.from : p.to,
        count: p.count,
        color: p.color,
      );
      // Annuler rend la main tout de suite : rien ne reste en attente.
      if (undo) queue.clear();
      _pourAt = clock.now;
      _pourDur = pourDuration(p.count);
      clock.schedule(clock.now + _pourDur);
    }
    if (c.status == GameStatus.won && winAt == null) {
      // La vague ne part qu'une fois le dernier versement posé.
      final start = pour == null ? clock.now : _pourAt! + _pourDur;
      winAt = start;
      clock.schedule(start + winDuration);
    }
    _retarget();
  }

  void _onClock() {
    if (_pour != null && pourT >= 1) {
      _pour = null;
      _retarget();
    }
    // Les appuis en attente repartent dès que le liquide est posé.
    _drain();
  }

  void dispose() {
    c.removeListener(_onController);
    clock.removeListener(_onClock);
  }
}
