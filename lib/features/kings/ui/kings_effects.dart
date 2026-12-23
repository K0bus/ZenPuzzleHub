import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/engine/game_controller.dart';
import '../state/kings_controller.dart';

/// Une onde qui part d'une case.
class KingsRipple {
  const KingsRipple(this.cell, this.start);

  final int cell;
  final double start;
}

/// Animations du plateau Rois.
///
/// Les effets sont déduits des changements du [KingsController] : on compare
/// l'état avant/après chaque coup et on date chaque nouveauté. Le peintre
/// relit ces dates pour dessiner la phase courante. Le ticker ne tourne que
/// tant qu'un effet est en cours, puis s'arrête.
///
/// Si [enabled] est faux (réglage « réduire les animations »), aucune date
/// n'est posée : tout est dessiné directement dans son état final.
class KingsEffects extends ChangeNotifier {
  KingsEffects(this.c, {required TickerProvider vsync, this.enabled = true})
    : _vsync = vsync {
    _snapshot();
    c.addListener(_onController);
  }

  final KingsController c;

  /// Faux quand l'utilisateur a demandé de réduire les animations.
  bool enabled;

  final TickerProvider _vsync;
  late final _ticker = _vsync.createTicker(_tick);

  double _now = 0;
  double _t0 = 0;
  double _until = 0;

  Set<int> _kings = {};
  Set<int> _dots = {};
  Set<int> _done = {};
  int _mistakes = 0;
  GameStatus _status = GameStatus.playing;

  /// Date de pose de chaque roi.
  final Map<int, double> kingAt = {};

  /// Date de retrait de chaque roi (pour le fondu de sortie).
  final Map<int, double> goneAt = {};

  /// Date d'apparition de chaque rond (peut être dans le futur : cascade).
  final Map<int, double> dotAt = {};

  /// Date de complétion de chaque ligne (0..n-1), colonne (n..2n-1) ou
  /// couleur (2n..3n-1).
  final Map<int, double> doneAt = {};
  final List<KingsRipple> ripples = [];

  /// Date de la dernière erreur.
  double? errorAt;

  /// Début de la vague de victoire.
  double? wonAt;

  double get now => _now;
  bool get isAnimating => _ticker.isActive;

  static const dropDuration = 0.42;
  static const landAfter = 0.24;
  static const rippleDuration = 0.55;
  static const dotDuration = 0.24;
  static const goneDuration = 0.22;
  static const haloDuration = 0.45;
  static const errorDuration = 0.7;
  static const winStagger = 0.11;
  static const winPulse = 0.5;

  /// Durée de la vague de victoire pour une grille de [n] lignes.
  static double winTotal(int n) => 0.15 + winStagger * n + rippleDuration;

  /// Début de la pulsation du roi de la ligne [row] à la victoire.
  double winStart(int row) => (wonAt ?? 0) + row * winStagger;

  /// Respiration douce des cases d'un indice (0..1).
  double get hintPulse =>
      enabled ? 0.5 + 0.5 * math.sin(_now * 2 * math.pi / 1.6) : 1;

  /// Avancement (0..1) d'un effet démarré à [start]. 1 si l'effet est absent
  /// ou si les animations sont coupées ; 0 tant que [start] est dans le futur.
  double phase(double? start, double duration) {
    if (start == null || !enabled) return 1;
    return ((_now - start) / duration).clamp(0.0, 1.0);
  }

  void _tick(Duration elapsed) {
    _now = _t0 + elapsed.inMicroseconds / 1e6;
    if (_now >= _until && !_continuous) _ticker.stop();
    notifyListeners();
  }

  /// L'indice respire tant qu'il est affiché.
  bool get _continuous => enabled && c.hint != null;

  void _schedule(double end) {
    _until = math.max(_until, end);
    if (!_ticker.isActive) {
      _t0 = _now;
      _ticker.start();
    }
  }

  void _snapshot() {
    final n = c.size;
    _kings = c.kings.toSet();
    _dots = {
      for (var i = 0; i < n * n; i++)
        if (c.hasDot(i)) i,
    };
    _done = _doneGroups(_kings);
    _mistakes = c.mistakes;
    _status = c.status;
  }

  Set<int> _doneGroups(Set<int> kings) {
    final n = c.size;
    return {
      for (final k in kings) ...[
        k ~/ n,
        n + k % n,
        2 * n + c.puzzle.regions[k],
      ],
    };
  }

  /// Cases d'une ligne, colonne ou couleur (voir [doneAt]).
  List<int> groupCells(int id) {
    final n = c.size;
    if (id < n) return [for (var k = 0; k < n; k++) id * n + k];
    if (id < 2 * n) return [for (var k = 0; k < n; k++) k * n + (id - n)];
    final reg = id - 2 * n;
    return [
      for (var i = 0; i < n * n; i++)
        if (c.puzzle.regions[i] == reg) i,
    ];
  }

  void _onController() {
    if (!enabled) {
      _snapshot();
      return;
    }
    final n = c.size;
    final t = _now;
    var end = t;

    final kings = c.kings.toSet();
    final added = kings.difference(_kings);
    final removed = _kings.difference(kings);
    for (final k in removed) {
      goneAt[k] = t;
      end = math.max(end, t + goneDuration);
    }
    for (final k in added) {
      kingAt[k] = t;
      ripples.add(KingsRipple(k, t + landAfter));
      end = math.max(end, t + landAfter + rippleDuration);
    }
    ripples.removeWhere((r) => r.start + rippleDuration < t);

    // Ronds : en cascade depuis le roi qui vient d'être posé, sinon d'un coup.
    final dots = {
      for (var i = 0; i < n * n; i++)
        if (c.hasDot(i)) i,
    };
    for (final i in dots.difference(_dots)) {
      var delay = 0.0;
      if (added.isNotEmpty && c.isAutoDot(i)) {
        final d = added
            .map(
              (k) => math.sqrt(
                math.pow(k ~/ n - i ~/ n, 2) + math.pow(k % n - i % n, 2),
              ),
            )
            .reduce(math.min);
        delay = landAfter * 0.6 + d * 0.035;
      }
      dotAt[i] = t + delay;
      end = math.max(end, t + delay + dotDuration);
    }

    // Lignes, colonnes et couleurs qui viennent d'avoir leur roi. À la
    // dernière pose, la victoire prend le relais.
    final done = _doneGroups(kings);
    if (kings.length < n) {
      for (final id in done.difference(_done)) {
        doneAt[id] = t + landAfter;
        end = math.max(end, t + landAfter + haloDuration + 0.45);
      }
    }

    if (c.mistakes > _mistakes && c.errorCell != null) {
      errorAt = t;
      end = math.max(end, t + errorDuration);
    }

    // Victoire : une vague de pulsations, du premier roi au dernier.
    if (c.status == GameStatus.won && _status != GameStatus.won) {
      wonAt = t + 0.15;
      for (final k in kings) {
        ripples.add(KingsRipple(k, winStart(k ~/ n)));
      }
      end = math.max(end, t + winTotal(n));
    }

    _kings = kings;
    _dots = dots;
    _done = done;
    _mistakes = c.mistakes;
    _status = c.status;
    if (end > t) _schedule(end);
    if (c.hint != null) _schedule(t);
  }

  @override
  void dispose() {
    c.removeListener(_onController);
    _ticker.dispose();
    super.dispose();
  }
}
