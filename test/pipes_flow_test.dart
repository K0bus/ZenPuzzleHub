import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/features/pipes/engine/pipes_engine.dart';
import 'package:zen_puzzle_hub/features/pipes/state/pipes_flow.dart';

void main() {
  // Ligne droite de 3 cases : source à l'ouest, arrivée à l'est.
  final masks = [Dir.w | Dir.e, Dir.w | Dir.e, Dir.w | Dir.e];
  PipesFlowModel model() => PipesFlowModel(size: 3, sourceCell: 0, sinkCell: 2);

  test('flowEntries donne l’ordre d’arrivée et le côté d’entrée', () {
    final e = PipesEngine.flowEntries(3, masks, 0);
    expect(e.keys.toList(), [0, 1, 2]);
    expect(e[0], Dir.w);
    expect(e[1], Dir.w);
  });

  test('le liquide monte tuile après tuile', () {
    final m = model()
      ..setTarget(PipesEngine.flowEntries(3, masks, 0), sinkOpen: true);
    m.tick(1 / PipesFlowModel.fillSpeed / 2);
    expect(m.level[0], closeTo(0.5, 1e-9));
    expect(m.level[1], 0);
    for (var k = 0; k < 40; k++) {
      m.tick(0.05);
    }
    expect(m.level.take(3), everyElement(1.0));
    expect(m.sinkLevel, 1.0);
  });

  test('le liquide redescend quand le lien est rompu', () {
    final m = model()
      ..setTarget(PipesEngine.flowEntries(3, masks, 0), sinkOpen: true);
    m.settle();
    m.setTarget(const {}, sinkOpen: false);
    for (var k = 0; k < 40; k++) {
      m.tick(0.05);
    }
    expect(m.level, everyElement(0.0));
    expect(m.sinkLevel, 0.0);
  });
}
