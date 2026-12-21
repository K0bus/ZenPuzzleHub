import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_session.dart';
import 'package:zen_puzzle_hub/core/progress/challenges.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/core/progress/progress.dart';
import 'package:zen_puzzle_hub/core/seed/daily_seed.dart';
import 'package:zen_puzzle_hub/core/storage/prefs_store.dart';

Future<ProviderContainer> container() async {
  SharedPreferences.setMockInitialValues({});
  final store = await PrefsStore.open();
  return ProviderContainer(
    overrides: [prefsStoreProvider.overrideWithValue(store)],
  );
}

void main() {
  test('niveau de jeu : le niveau N demande N grilles', () {
    expect(gameLevel(0).level, 1);
    expect(gameLevel(1).level, 2);
    expect(gameLevel(2).level, 2);
    expect(gameLevel(3).level, 3);
    // 1 + 2 + … + 13 = 91 grilles : niveau 14.
    expect(gameLevel(91).level, 14);
    expect(gameLevel(91).current, 0);
  });

  test('niveau du joueur : 200·N − 100 XP par niveau', () {
    expect(playerLevel(0).needed, 100);
    expect(playerLevel(100).level, 2);
    final l12 = playerLevel(
      List.generate(11, (i) => 200 * (i + 1) - 100).reduce((a, b) => a + b) +
          850,
    );
    expect(l12.level, 12);
    expect(l12.current, 850);
    expect(l12.needed, 2300);
  });

  test('une victoire verse galets, XP, série et défi du jour', () async {
    final c = await container();
    final ctrl = c.read(progressProvider.notifier);
    final before = c.read(progressProvider).pebbles;
    final reward = ctrl.recordWin(
      GameSession.daily(GameKind.kings, today()),
      const Duration(seconds: 40),
      perfect: false,
    );
    final p = c.read(progressProvider);
    expect(reward.pebbles, dailyDifficulty(today()).reward);
    expect(reward.bonus, dailyGameReward);
    expect(p.pebbles, before + reward.pebbles + reward.bonus);
    expect(p.currentStreak, 1);
    expect(p.isDailyDone(GameKind.kings, today()), isTrue);
    expect(p.stats(GameKind.kings).wins, 1);
    expect(p.winsInWeekOf(GameKind.kings, today()), 1);
  });

  test('le défi de galets du jour se déclenche une seule fois', () async {
    final c = await container();
    final ctrl = c.read(progressProvider.notifier);
    var bonus = 0;
    for (var i = 0; i < 4; i++) {
      bonus += ctrl
          .recordWin(
            GameSession.free(GameKind.sudoku, Difficulty.hard, 'mini6'),
            const Duration(seconds: 30),
            perfect: false,
          )
          .bonus;
    }
    // 4 × 20 = 80 galets ≥ 60 : récompense de 15, versée une fois.
    expect(bonus, dailyPebbleReward);
  });

  test('trois indices offerts par jour, puis payants', () async {
    final c = await container();
    final ctrl = c.read(progressProvider.notifier);
    final start = c.read(progressProvider).pebbles;
    for (var i = 0; i < freeHintsPerDay; i++) {
      expect(ctrl.spendHint(), isTrue);
    }
    expect(c.read(progressProvider).freeHintsLeft, 0);
    expect(c.read(progressProvider).pebbles, start);
    expect(ctrl.spendHint(), isTrue);
    expect(c.read(progressProvider).pebbles, start - hintCost);
  });
}
