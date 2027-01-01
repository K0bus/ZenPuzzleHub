import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/engine/game_session.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/core/seed/daily_seed.dart';

void main() {
  test('un défi rattrapé affiche sa date, celui du jour non', () {
    final now = GameSession.daily(GameKind.lights, today());
    final past = GameSession.daily(GameKind.lights, DateTime(2025, 3, 2));
    expect(now.subtitle, startsWith('Défi du jour · '));
    expect(past.subtitle, startsWith('Défi du 2/03 · '));
    expect(past.shortSubtitle, startsWith('Défi du 2/03 · '));
  });
}
