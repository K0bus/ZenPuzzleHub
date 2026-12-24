import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/features/pipes/engine/pipes_engine.dart';
import 'package:zen_puzzle_hub/features/pipes/state/pipes_flow.dart';

void main() {
  // Ligne droite de 3 cases : source à l'ouest, arrivée à l'est.
  final masks = [Dir.w | Dir.e, Dir.w | Dir.e, Dir.w | Dir.e];
  PipesFlowModel model() => PipesFlowModel(size: 3, sourceCell: 0, sinkCell: 2);
  PipesFlowModel wet(PipesFlowModel m) =>
      m..setTarget(PipesEngine.flowEntries(3, masks, 0), sinkOpen: true);
  void run(PipesFlowModel m, double seconds) {
    for (var t = 0.0; t < seconds; t += 0.02) {
      m.tick(0.02);
    }
  }

  test('flowEntries donne l’ordre d’arrivée et le côté d’entrée', () {
    final e = PipesEngine.flowEntries(3, masks, 0);
    expect(e.keys.toList(), [0, 1, 2]);
    expect(e[0], Dir.w);
    expect(e[1], Dir.w);
  });

  test(
    'le front avance en continu : une tuile ne démarre qu’après la précédente',
    () {
      final m = wet(model());
      run(m, 0.15);
      expect(m.level[0], inInclusiveRange(0.01, 0.99));
      expect(m.level[1], 0);
      run(m, 5);
      expect(m.level.take(3), everyElement(1.0));
      expect(m.sinkLevel, 1.0);
      expect(m.sinkFull, isTrue);
    },
  );

  test('le front accélère doucement au départ', () {
    final m = wet(model());
    m.tick(0.02);
    final first = m.level[0];
    expect(first, lessThan(PipesFlowModel.cruiseSpeed * 0.02));
    m.tick(0.02);
    expect(m.level[0] - first, greaterThan(first));
  });

  test('le liquide se retire depuis l’extrémité vers la coupure', () {
    final m = wet(model());
    m.settle();
    m.setTarget(const {}, sinkOpen: false);
    m.tick(0.1);
    // Seule la dernière tuile se vide d’abord.
    expect(m.level[2], lessThan(1));
    expect(m.level[1], 1);
    expect(m.level[0], 1);
    run(m, 5);
    expect(m.level, everyElement(0.0));
    expect(m.sinkLevel, 0.0);
  });

  test('couper en cours de route laisse le reste couler', () {
    final m = wet(model());
    m.settle();
    // La tuile 2 est tournée : seules 0 et 1 restent reliées.
    m.setTarget({0: Dir.w, 1: Dir.w}, sinkOpen: false);
    run(m, 3);
    expect(m.level.take(3), [1.0, 1.0, 0.0]);
    expect(m.sinkLevel, 0.0);
  });

  test('reprise sans saut quand on referme pendant l’écoulement', () {
    final m = wet(model());
    run(m, 0.3);
    final before = m.level[0];
    expect(before, inExclusiveRange(0, 1));
    m.setTarget(const {}, sinkOpen: false);
    m.tick(0.02);
    expect((m.level[0] - before).abs(), lessThan(0.15));
    m.setTarget(PipesEngine.flowEntries(3, masks, 0), sinkOpen: true);
    final mid = m.level[0];
    m.tick(0.02);
    expect((m.level[0] - mid).abs(), lessThan(0.15));
  });

  test('pathToSink va de la source à l’arrivée, seulement si reliée', () {
    final m = wet(model());
    expect(m.pathToSink(), [0, 1, 2]);
    m.setTarget({0: Dir.w, 1: Dir.w}, sinkOpen: false);
    expect(m.pathToSink(), isEmpty);
  });

  test('les branches non reliées restent vides', () {
    // 2x2 : ligne du haut reliée, ligne du bas isolée.
    final grid = [Dir.w | Dir.e, Dir.w | Dir.e, Dir.w | Dir.e, Dir.w | Dir.e];
    final m = PipesFlowModel(size: 2, sourceCell: 0, sinkCell: 1)
      ..setTarget(PipesEngine.flowEntries(2, grid, 0), sinkOpen: true);
    run(m, 5);
    expect(m.level, [1.0, 1.0, 0.0, 0.0]);
  });

  test('la victoire accélère l’écoulement', () {
    final slow = wet(model());
    final fast = wet(model())..boost();
    run(slow, 0.5);
    run(fast, 0.5);
    expect(
      fast.level.reduce((a, b) => a + b),
      greaterThan(slow.level.reduce((a, b) => a + b)),
    );
  });
}
