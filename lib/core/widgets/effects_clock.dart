import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

/// Horloge maîtresse des animations d'un plateau (modèle du jeu Rois).
///
/// Un seul [Ticker], une horloge en secondes ([now]) et des dates d'effets :
/// chaque effet note sa date de départ, et le peintre lit [phase] (0..1).
/// Le ticker ne tourne que tant qu'un effet est en cours ([schedule]) ou
/// qu'une animation continue est demandée ([continuous]), puis s'arrête.
///
/// Si [enabled] est faux (réglage « réduire les animations »), [phase] vaut
/// toujours 1 : tout est dessiné directement dans son état final.
///
/// À brancher dans le peintre avec `repaint: clock` (ou
/// `Listenable.merge([controller, clock])`) : le peintre lit alors l'état à
/// jour à chaque image, sans valeur figée à sa construction.
class EffectsClock extends ChangeNotifier {
  EffectsClock(TickerProvider vsync, {this.enabled = true}) {
    _ticker = vsync.createTicker(_tick);
  }

  /// Faux quand l'utilisateur a demandé de réduire les animations.
  bool enabled;

  /// Vrai tant qu'une animation sans fin (ex. indice qui respire) est
  /// demandée : le ticker reste alors actif.
  bool Function()? continuous;

  late final Ticker _ticker;
  double _now = 0;
  double _t0 = 0;
  double _until = 0;

  /// Secondes écoulées sur l'horloge maîtresse (continue d'un arrêt à l'autre).
  double get now => _now;
  bool get isAnimating => _ticker.isActive;

  /// Plafond d'un pas de temps : un gros frame ne fait pas sauter l'animation.
  static const maxStep = 0.05;

  /// Avancement (0..1) d'un effet démarré à [start]. 1 si l'effet est absent
  /// ou si les animations sont coupées ; 0 tant que [start] est dans le futur.
  double phase(double? start, double duration) {
    if (start == null || !enabled) return 1;
    return ((_now - start) / duration).clamp(0.0, 1.0);
  }

  /// Garantit que le ticker tourne jusqu'à la date [end] (en secondes sur
  /// l'horloge maîtresse). Sans effet si les animations sont coupées.
  void schedule(double end) {
    if (!enabled) return;
    _until = math.max(_until, end);
    _wake();
  }

  /// Date d'aujourd'hui + [seconds] : pratique pour dater un effet futur.
  double after(double seconds) => _now + seconds;

  /// Relance le ticker si [continuous] le demande (à appeler quand l'état
  /// qui l'alimente change).
  void wake() {
    if (enabled && (continuous?.call() ?? false)) _wake();
  }

  void _wake() {
    if (_ticker.isActive) return;
    _t0 = _now;
    _ticker.start();
  }

  void _tick(Duration elapsed) {
    _now = _t0 + elapsed.inMicroseconds / 1e6;
    final keep = continuous?.call() ?? false;
    if (_now >= _until && !(enabled && keep)) _ticker.stop();
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}
