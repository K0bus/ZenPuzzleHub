import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/widgets/effects_clock.dart';

class _Host extends StatefulWidget {
  const _Host({required this.onClock});

  final void Function(EffectsClock clock) onClock;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> with SingleTickerProviderStateMixin {
  late final EffectsClock clock = EffectsClock(this);

  @override
  void initState() {
    super.initState();
    widget.onClock(clock);
  }

  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox();
}

void main() {
  testWidgets('phase, arrêt du ticker et mode réduit', (tester) async {
    late EffectsClock clock;
    await tester.pumpWidget(_Host(onClock: (c) => clock = c));

    // Effet absent : état final.
    expect(clock.phase(null, 1), 1);
    expect(clock.isAnimating, isFalse);

    clock.schedule(clock.after(0.5));
    expect(clock.isAnimating, isTrue);
    final start = clock.now;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    final mid = clock.phase(start, 0.5);
    expect(mid, inExclusiveRange(0, 1));

    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 100));
    expect(clock.phase(start, 0.5), 1);
    expect(clock.isAnimating, isFalse);

    // Mode réduit : rien ne s'anime, tout est à 1.
    clock.enabled = false;
    clock.schedule(clock.after(1));
    expect(clock.isAnimating, isFalse);
    expect(clock.phase(clock.now + 5, 1), 1);
  });
}
