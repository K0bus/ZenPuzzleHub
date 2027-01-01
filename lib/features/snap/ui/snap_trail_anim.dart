import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../../../core/widgets/effects_clock.dart';

/// État animé du serpentin : longueur affichée qui s'étend ou se rétracte en
/// douceur, et phase d'un flux qui court du 1 vers la pointe du trait.
///
/// Logique pure (sans widget) pour rester testable.
class SnapTrailAnim extends ChangeNotifier {
  /// Vitesse d'approche (1/s) : plus grand = plus nerveux.
  static const double rate = 14;

  /// Durée d'un cycle du flux, en secondes.
  static const double flowPeriod = 2.2;

  /// Après un coup, le flux coule [flowHold] secondes puis s'éteint en
  /// [flowFade] secondes : le plateau redevient immobile.
  static const double flowHold = 1.8;
  static const double flowFade = 0.8;

  /// Cases affichées (le tracé peut garder des cases déjà retirées du jeu le
  /// temps de se rétracter).
  List<int> cells = const [];

  /// Nombre de segments visibles (fractionnaire).
  double shown = 0;

  /// Nombre de segments visés.
  double get target => math.max(0, _target.toDouble());
  int _target = 0;

  /// Phase du flux, dans [0, 1).
  double flow = 0;

  /// Intensité du flux et de la pointe qui respire (0 : au repos).
  double energy = 0;

  /// Secondes de flux restantes avant l'extinction.
  double _hold = 0;

  /// Mode « réduire les animations » : trait toujours à sa longueur cible,
  /// sans flux ni pointe animés.
  bool reduced = false;

  bool get settled => (shown - _target).abs() < 0.001;

  /// Vrai tant qu'il reste quelque chose à animer.
  bool get active => !settled || _hold > 0 || energy > 0;

  /// Laisse le flux s'éteindre sans attendre (victoire).
  void rest() => _hold = 0;

  /// Synchronise avec le trait du jeu. Avec [instant] (ou en mode réduit), le
  /// trait est affiché d'emblée à sa longueur cible.
  void sync(List<int> trail, {bool instant = false}) {
    var k = 0;
    final m = math.min(cells.length, trail.length);
    while (k < m && cells[k] == trail[k]) {
      k++;
    }
    final goal = math.max(0, trail.length - 1);
    if (goal != _target || k < trail.length) _hold = flowHold;
    _target = goal;
    final retracting = k == trail.length && trail.length < cells.length;
    if (retracting) {
      // On garde les anciennes cases jusqu'à la fin de la rétraction.
    } else {
      cells = List.of(trail);
      // Branche différente : on ne peut pas montrer plus que le tronc commun.
      shown = math.min(shown, math.max(0, k - 1).toDouble());
      if (trail.length <= 1) shown = 0;
    }
    if (instant || reduced) {
      cells = List.of(trail);
      shown = target;
      _hold = energy = 0;
    }
    notifyListeners();
  }

  /// Avance de [dt] secondes.
  void step(double dt) {
    final goal = _target.toDouble();
    if (!settled) {
      final k = 1 - math.exp(-rate * dt);
      shown += (goal - shown) * k;
      if ((goal - shown).abs() < 0.001) shown = goal;
    }
    if (shown <= _target && cells.length > _target + 1) {
      cells = cells.sublist(0, _target + 1);
    }
    if (_hold > 0) {
      _hold -= dt;
      energy = math.min(1, energy + dt / 0.25);
    } else {
      energy = math.max(0, energy - dt / flowFade);
    }
    // Éteint, le flux repartira du début du trait.
    flow = energy == 0 ? 0 : (flow + dt / flowPeriod) % 1;
    notifyListeners();
  }

  /// Points du tracé visible, avec la fraction de chaque pas (0..1).
  /// Le dernier point est interpolé selon [shown].
  List<Offset> points(Offset Function(int cell) center) {
    if (cells.isEmpty) return const [];
    final whole = math.min(shown.floor(), cells.length - 1);
    final out = [for (var i = 0; i <= whole; i++) center(cells[i])];
    final frac = shown - whole;
    if (frac > 0.001 && whole + 1 < cells.length) {
      out.add(Offset.lerp(out.last, center(cells[whole + 1]), frac)!);
    }
    return out;
  }

  /// Dégradé du début (0) à la fin (1) du serpentin.
  static Color gradient(double t) =>
      Color.lerp(const Color(0xFF8CC5B8), const Color(0xFFF2B48C), t)!;

  /// Intensité du flux (0..1) en [pos] (en segments), pour une pointe à [len].
  static double pulse(double flow, double pos, double len) {
    final center = flow * (len + 3) - 1.5;
    final d = (pos - center) / 0.9;
    return math.exp(-d * d);
  }
}

/// Durée de la vague de lumière de victoire le long du trait (à garder sous
/// le `winDelay` de l'écran).
const snapWaveSeconds = 0.8;

/// Période (en secondes) de la respiration de l'indice.
const snapHintPeriod = 1.6;

/// Dates des effets du plateau Snap, sur l'horloge maîtresse [clock].
class SnapEffects {
  SnapEffects(this.clock);

  final EffectsClock clock;

  /// Début de la vague de victoire (`null` : pas de victoire à animer).
  double? wonAt;

  /// Respiration (0..1) de l'indice ; 0,5 si les animations sont coupées.
  double hintBreath() => clock.enabled
      ? 0.5 + 0.5 * math.sin(clock.now * 2 * math.pi / snapHintPeriod)
      : 0.5;
}
