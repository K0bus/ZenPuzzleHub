import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/engine/game_controller.dart';
import '../../../core/widgets/effects_clock.dart';
import '../state/slide_controller.dart';

/// Dates des effets du plateau Taquin, sur l'horloge maîtresse [clock].
///
/// Chaque tuile (repérée par son numéro) glisse de la position où elle était
/// affichée vers sa case. Les positions sont en cases : x = colonne, y = ligne.
///
/// Si les animations sont coupées, [EffectsClock.phase] vaut toujours 1 : les
/// tuiles sont dessinées directement à leur place.
class SlideEffects {
  SlideEffects(this.clock, this.c) {
    _snapshot();
    c.addListener(_onController);
  }

  final EffectsClock clock;
  final SlideController c;

  static const slideSeconds = 0.2;
  static const refuseSeconds = 0.32;
  static const placedSeconds = 0.25;
  static const fillSeconds = 0.7;
  static const waveDelay = 0.2;
  static const waveSeconds = 0.9;

  /// Temps laissé à la célébration avant la carte de victoire.
  static const winDelay = Duration(milliseconds: 1250);

  final Map<int, Offset> _slideFrom = {};
  final Map<int, double> _slideAt = {};

  /// Date à laquelle chaque tuile a rejoint sa bonne place.
  final Map<int, double> placedAt = {};

  /// Dernière tuile touchée qui ne pouvait pas bouger.
  int? refused;
  double? _refusedAt;

  /// Moment de la victoire.
  double? wonAt;

  /// Case de l'indice affiché.
  Set<int> hinted = const {};

  List<int> _tiles = const [];
  GameStatus _status = GameStatus.playing;

  /// Avancée du doigt vers la case vide, en cases.
  final ValueNotifier<double> drag = ValueNotifier(0);
  Set<int> _dragged = const {};
  Offset _dragDir = Offset.zero;

  bool get dragging => _dragged.isNotEmpty;

  /// Respiration douce de l'indice (0..1).
  double get hintPulse =>
      clock.enabled ? 0.5 + 0.5 * math.sin(clock.now * 2 * math.pi / 1.6) : 1;

  /// Petit « non » de la tête de la tuile refusée, en cases.
  double shake(int tile) {
    if (tile != refused) return 0;
    final p = clock.phase(_refusedAt, refuseSeconds);
    return math.sin(p * math.pi * 4) * (1 - p) * 0.05;
  }

  /// Gonflement (0..1) de la case à la victoire : une vague en diagonale.
  double wave(int cell) {
    if (wonAt == null) return 0;
    final p = clock.phase(wonAt! + waveDelay, waveSeconds);
    final n = c.size;
    final late = (cell ~/ n + cell % n) / (2 * (n - 1));
    return math.sin((p * 1.6 - late * 0.6).clamp(0.0, 1.0) * math.pi);
  }

  /// Position affichée de la tuile [tile], rangée en case [cell].
  Offset positionOf(int tile, int cell) {
    final n = c.size;
    var at = Offset((cell % n).toDouble(), (cell ~/ n).toDouble());
    final from = _slideFrom[tile];
    if (from != null) {
      final p = clock.phase(_slideAt[tile], slideSeconds);
      at = Offset.lerp(from, at, Curves.easeOutCubic.transform(p))!;
    }
    return _dragged.contains(tile) ? at + _dragDir * drag.value : at;
  }

  /// Le doigt prend la tuile de la case [cell] et celles qui la séparent du
  /// vide.
  void startDrag(int cell) {
    final n = c.size, b = c.blank;
    final row = cell ~/ n == b ~/ n;
    final step = (row ? 1 : n) * (cell > b ? 1 : -1);
    _dragDir = row ? Offset(-step.sign * 1.0, 0) : Offset(0, -step.sign * 1.0);
    _dragged = {for (var at = b; at != cell; at += step) c.tiles[at + step]};
    drag.value = 0;
  }

  void updateDrag(Offset delta) {
    if (!dragging) return;
    final along = delta.dx * _dragDir.dx + delta.dy * _dragDir.dy;
    drag.value = (drag.value + along).clamp(0.0, 1.0);
  }

  /// Le doigt lâche les tuiles : elles repartent de leur position affichée.
  /// Vrai si le geste, par sa distance ou sa vitesse (cases par seconde),
  /// valide le coup.
  bool endDrag(Offset velocity) {
    if (!dragging) return false;
    final speed = velocity.dx * _dragDir.dx + velocity.dy * _dragDir.dy;
    final commit =
        drag.value > 0 && speed > -3 && (drag.value > 0.35 || speed > 3);
    _release(_tiles);
    return commit;
  }

  /// La tuile [tile] ne peut pas bouger.
  void refuse(int tile) {
    if (!clock.enabled) return;
    refused = tile;
    _refusedAt = clock.now;
    clock.schedule(clock.after(refuseSeconds));
  }

  void _slide(int tile, Offset from) {
    _slideFrom[tile] = from;
    _slideAt[tile] = clock.now;
  }

  void _release(List<int> tiles) {
    final moved = clock.enabled && drag.value > 0;
    for (final tile in _dragged) {
      if (moved) _slide(tile, positionOf(tile, tiles.indexOf(tile)));
    }
    _dragged = const {};
    if (moved) clock.schedule(clock.after(slideSeconds));
    drag.value = 0;
  }

  void _snapshot() {
    _tiles = List.of(c.tiles);
    _status = c.status;
    hinted = c.hint?.cells.toSet() ?? const {};
  }

  void _onController() {
    // Le plateau change sous le doigt (annulation…) : on lâche les tuiles.
    if (dragging && !_sameTiles()) _release(_tiles);
    if (!clock.enabled) {
      _snapshot();
      return;
    }
    final t = clock.now;
    var end = t;
    for (var i = 0; i < _tiles.length; i++) {
      final tile = c.tiles[i];
      if (tile == 0 || tile == _tiles[i]) continue;
      _slide(tile, positionOf(tile, _tiles.indexOf(tile)));
      end = math.max(end, t + slideSeconds);
      if (tile == i + 1) {
        placedAt[tile] = t + slideSeconds * 0.5;
        end = math.max(end, placedAt[tile]! + placedSeconds);
      }
    }
    if (c.status == GameStatus.won && _status != GameStatus.won) {
      wonAt = t;
      end = math.max(end, t + waveDelay + waveSeconds);
    }
    _snapshot();
    if (end > t) clock.schedule(end);
    clock.wake();
  }

  bool _sameTiles() {
    for (var i = 0; i < _tiles.length; i++) {
      if (_tiles[i] != c.tiles[i]) return false;
    }
    return true;
  }

  void dispose() {
    c.removeListener(_onController);
    drag.dispose();
  }
}
