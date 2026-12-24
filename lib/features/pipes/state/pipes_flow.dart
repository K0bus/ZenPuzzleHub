import '../engine/pipes_engine.dart';

/// Niveau de liquide de chaque tuile : il monte tuile après tuile depuis la
/// source le long des tuyaux connectés, et redescend quand le lien est rompu.
class PipesFlowModel {
  PipesFlowModel({
    required this.size,
    required this.sourceCell,
    required this.sinkCell,
  }) : level = List.filled(size * size, 0.0),
       entry = List.filled(size * size, Dir.w);

  /// Tuiles remplies par seconde.
  static const fillSpeed = 6.0;
  static const drainSpeed = 9.0;

  final int size;
  final int sourceCell;
  final int sinkCell;

  /// Remplissage de 0 à 1 : la première moitié couvre le bras d'entrée,
  /// la seconde les autres bras.
  final List<double> level;

  /// Côté par lequel le liquide entre dans chaque tuile.
  final List<int> entry;

  /// Remplissage du tuyau qui mène à l'arrivée.
  double sinkLevel = 0;

  Map<int, int> _target = const {};
  bool _sinkOpen = false;

  /// Nouvel état voulu : cases mouillées et arrivée ouverte ou non.
  void setTarget(Map<int, int> entries, {required bool sinkOpen}) {
    _target = entries;
    _sinkOpen = sinkOpen;
  }

  /// Avance l'écoulement de [dt] secondes ; vrai si quelque chose a bougé.
  bool tick(double dt) {
    var moved = false;
    for (final e in _target.entries) {
      final i = e.key;
      entry[i] = e.value;
      if (level[i] >= 1) continue;
      final parent = i == sourceCell
          ? -1
          : PipesEngine.neighbor(size, i, e.value);
      if (parent >= 0 && level[parent] < 1) continue;
      level[i] = (level[i] + dt * fillSpeed).clamp(0.0, 1.0);
      moved = true;
    }
    for (var i = 0; i < level.length; i++) {
      if (level[i] > 0 && !_target.containsKey(i)) {
        level[i] = (level[i] - dt * drainSpeed).clamp(0.0, 1.0);
        moved = true;
      }
    }
    final wantSink = _sinkOpen && level[sinkCell] >= 1;
    final before = sinkLevel;
    sinkLevel = (sinkLevel + (wantSink ? dt * fillSpeed : -dt * drainSpeed))
        .clamp(0.0, 1.0);
    return moved || before != sinkLevel;
  }

  /// Atteint tout de suite l'état voulu (animations réduites).
  void settle() {
    for (var i = 0; i < level.length; i++) {
      level[i] = _target.containsKey(i) ? 1 : 0;
      if (_target.containsKey(i)) entry[i] = _target[i]!;
    }
    sinkLevel = _sinkOpen && _target.containsKey(sinkCell) ? 1 : 0;
  }
}
