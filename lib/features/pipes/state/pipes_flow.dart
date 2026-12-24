import '../engine/pipes_engine.dart';

/// Écoulement continu du liquide le long du réseau relié à la source.
///
/// Chaque tuile garde un remplissage `level` de 0 à 1 mesuré le long de son
/// chemin (bras d'entrée jusqu'au centre sur la première moitié, bras de
/// sortie sur la seconde). Une tuile ne progresse que si celle qui la nourrit
/// est pleine, et toutes avancent à la même vitesse en distance : le front
/// glisse donc sans à-coup d'une tuile à l'autre. Quand le lien est rompu, le
/// liquide se retire de la même façon, depuis les extrémités vers la coupure.
class PipesFlowModel {
  PipesFlowModel({
    required this.size,
    required this.sourceCell,
    required this.sinkCell,
  }) : level = List.filled(size * size, 0.0),
       entry = List.filled(size * size, Dir.w);

  /// Longueur du tuyau d'amenée et de sortie, en tuiles.
  static const stubLength = 0.25;

  /// Vitesse de croisière du front, en tuiles par seconde.
  static const cruiseSpeed = 5.0;

  /// Vitesse quand la victoire est acquise : le liquide rejoint vite l'arrivée.
  static const boostSpeed = 26.0;

  /// Le retrait est un peu plus rapide que le remplissage.
  static const drainFactor = 1.5;

  /// Accélération douce au départ (tuiles par seconde²).
  static const _accel = 14.0;

  final int size;
  final int sourceCell;
  final int sinkCell;

  /// Remplissage de chaque tuile, de 0 à 1.
  final List<double> level;

  /// Côté par lequel le liquide entre dans chaque tuile.
  final List<int> entry;

  /// Remplissage du tuyau qui mène à l'arrivée.
  double sinkLevel = 0;

  /// Vrai quand le liquide atteint l'arrivée.
  bool get sinkFull => sinkLevel >= 1;

  Map<int, int> _target = const {};
  bool _sinkOpen = false;
  bool _boost = false;
  double _speed = 0;

  /// Nouvel état voulu : cases mouillées (avec leur côté d'entrée) et arrivée
  /// ouverte ou non.
  void setTarget(Map<int, int> entries, {required bool sinkOpen}) {
    _target = entries;
    _sinkOpen = sinkOpen;
  }

  /// Fait couler plus vite (victoire).
  void boost() => _boost = true;

  /// Chemin de la source à l'arrivée dans l'état voulu, ou vide.
  List<int> pathToSink() {
    if (!_sinkOpen || !_target.containsKey(sinkCell)) return const [];
    final path = <int>[sinkCell];
    var i = sinkCell;
    while (i != sourceCell) {
      i = PipesEngine.neighbor(size, i, _target[i]!);
      if (i < 0 || path.length > level.length) return const [];
      path.add(i);
    }
    return path.reversed.toList();
  }

  /// Avance l'écoulement de [dt] secondes ; vrai si quelque chose a bougé.
  bool tick(double dt) {
    final top = _boost ? boostSpeed : cruiseSpeed;
    var moved = false;
    // Montée douce de la vitesse tant que ça coule (départ non nul).
    _speed = (_speed + _accel * dt).clamp(0.3, top);
    final fill = dt * _speed;
    final drain = fill * drainFactor;
    for (final e in _target.entries) {
      final i = e.key;
      entry[i] = e.value;
      if (level[i] >= 1) continue;
      final parent = i == sourceCell
          ? -1
          : PipesEngine.neighbor(size, i, e.value);
      if (parent >= 0 && level[parent] < 1) continue;
      level[i] = (level[i] + fill).clamp(0.0, 1.0);
      moved = true;
    }
    // Une tuile coupée se vide seulement quand celles qu'elle alimentait sont
    // vides : le liquide se retire de l'extrémité vers la coupure.
    final held = <int>{};
    for (var j = 0; j < level.length; j++) {
      if (level[j] <= 0 || _target.containsKey(j)) continue;
      final p = PipesEngine.neighbor(size, j, entry[j]);
      if (p >= 0) held.add(p);
    }
    for (var i = 0; i < level.length; i++) {
      if (level[i] > 0 && !_target.containsKey(i) && !held.contains(i)) {
        level[i] = (level[i] - drain).clamp(0.0, 1.0);
        moved = true;
      }
    }
    final wantSink = _sinkOpen && level[sinkCell] >= 1;
    final before = sinkLevel;
    if (wantSink) {
      sinkLevel = (sinkLevel + fill / stubLength).clamp(0.0, 1.0);
    } else if (sinkLevel > 0) {
      sinkLevel = (sinkLevel - drain / stubLength).clamp(0.0, 1.0);
    }
    moved = moved || before != sinkLevel;
    // Rien ne bouge : la prochaine reprise repart doucement.
    if (!moved) _speed = 0;
    return moved;
  }

  /// Atteint tout de suite l'état voulu (animations réduites).
  void settle() {
    for (var i = 0; i < level.length; i++) {
      level[i] = _target.containsKey(i) ? 1 : 0;
      if (_target.containsKey(i)) entry[i] = _target[i]!;
    }
    sinkLevel = _sinkOpen && _target.containsKey(sinkCell) ? 1 : 0;
    _speed = 0;
  }
}
