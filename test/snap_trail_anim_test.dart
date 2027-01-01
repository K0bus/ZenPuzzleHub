import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/features/snap/ui/snap_trail_anim.dart';

void main() {
  Offset c(int i) => Offset(i * 10.0, 0);

  test("s'étend progressivement vers la longueur visée", () {
    final a = SnapTrailAnim()..sync([0, 1, 2]);
    expect(a.shown, 0);
    a.step(0.016);
    expect(a.shown, greaterThan(0));
    expect(a.shown, lessThan(2));
    for (var i = 0; i < 100; i++) {
      a.step(0.016);
    }
    expect(a.shown, 2);
    expect(a.settled, isTrue);
  });

  test('se rétracte en gardant les cases jusqu’au bout', () {
    final a = SnapTrailAnim()..sync([0, 1, 2, 3]);
    for (var i = 0; i < 100; i++) {
      a.step(0.016);
    }
    a.sync([0, 1]);
    expect(a.cells.length, 4);
    a.step(0.016);
    expect(a.shown, lessThan(3));
    for (var i = 0; i < 100; i++) {
      a.step(0.016);
    }
    expect(a.shown, 1);
    expect(a.cells, [0, 1]);
  });

  test('un trait vidé repart de zéro', () {
    final a = SnapTrailAnim()..sync([0, 1, 2]);
    for (var i = 0; i < 100; i++) {
      a.step(0.016);
    }
    a.sync([5]);
    expect(a.shown, 0);
    expect(a.points(c), [c(5)]);
  });

  test('points interpole la pointe', () {
    final a = SnapTrailAnim()..sync([0, 1, 2]);
    a.shown = 1.5;
    expect(a.points(c), [c(0), c(1), const Offset(15, 0)]);
  });

  test('dégradé et flux bornés', () {
    expect(SnapTrailAnim.gradient(0), const Color(0xFF8CC5B8));
    expect(SnapTrailAnim.gradient(1), const Color(0xFFF2B48C));
    final p = SnapTrailAnim.pulse(0.5, 3, 6);
    expect(p, inInclusiveRange(0, 1));
  });

  test('le flux coule après un coup puis s’éteint', () {
    final a = SnapTrailAnim()..sync([0, 1, 2]);
    void run(double seconds) {
      for (var t = 0.0; t < seconds; t += 0.016) {
        a.step(0.016);
      }
    }

    run(1);
    expect(a.energy, 1);
    run(1.2);
    expect(a.energy, inExclusiveRange(0, 1));
    run(1);
    expect(a.energy, 0);
    expect(a.active, isFalse);
    // Même trait (indice, message) : rien ne repart ; un nouveau pas, si.
    a.sync([0, 1, 2]);
    expect(a.active, isFalse);
    a.sync([0, 1, 2, 3]);
    expect(a.active, isTrue);
    a.rest();
    run(1);
    expect(a.active, isFalse);
  });

  test('reprise : trait affiché d’emblée, sans flux', () {
    final a = SnapTrailAnim()..sync([0, 1, 2], instant: true);
    expect(a.shown, 2);
    expect(a.active, isFalse);
  });
}
