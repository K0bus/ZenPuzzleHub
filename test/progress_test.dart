import 'dart:convert';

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

/// Récompenses des défis variés (jour et semaine) déjà terminés.
int _varied(Progress p) => [
  for (final period in ChallengePeriod.values)
    for (final c in challengesFor(p, period, today()))
      if (c.icon != null && c.done) c.reward,
].fold(0, (a, b) => a + b);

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
    // Selon la date, un défi varié peut tomber avec cette grille.
    expect(reward.bonus, dailyGameReward + _varied(p));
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
    expect(bonus, dailyPebbleReward + _varied(c.read(progressProvider)));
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

  test('les compteurs alimentent les défis variés', () async {
    final c = await container();
    final ctrl = c.read(progressProvider.notifier);
    void play(GameKind kind, Difficulty d, {int hints = 0}) => ctrl.recordWin(
      GameSession.free(kind, d, kind.variants.first.id),
      const Duration(seconds: 30),
      perfect: d == Difficulty.easy,
      hints: hints,
    );
    play(GameKind.kings, Difficulty.easy);
    play(GameKind.kings, Difficulty.hard, hints: 1);
    play(GameKind.snap, Difficulty.expert);
    final p = c.read(progressProvider);
    expect(p.dayCount(Tally.grids, today()), 3);
    expect(p.dayCount(Tally.games, today()), 2);
    expect(p.dayCount(Tally.perfect, today()), 1);
    expect(p.dayCount(Tally.noHint, today()), 2);
    expect(p.dayCount(Tally.hard, today()), 2);
    expect(p.dayCount(Tally.game(GameKind.kings), today()), 2);
    expect(p.weekCount(Tally.days, today()), 1);
    expect(p.dayCount(Tally.grids, dayBefore(today())), 0);
    final again = Progress.fromJson(p.toJson());
    expect(again.dayTally, p.dayTally);
    expect(again.weekTally, p.weekTally);
  });

  test('défis variés : stables pour une date, distincts, et changeants', () {
    List<String> ids(DateTime d, ChallengePeriod period) => [
      for (final c in challengesFor(const Progress(), period, d))
        if (c.icon != null) c.title,
    ];
    final titles = <String>{};
    for (var i = 0; i < 60; i++) {
      final d = DateTime(2027, 1, 1 + i);
      for (final period in ChallengePeriod.values) {
        final a = ids(d, period);
        expect(a, hasLength(variedPerPeriod));
        expect(a.toSet(), hasLength(variedPerPeriod));
        expect(ids(d, period), a);
      }
      titles.addAll(ids(d, ChallengePeriod.day));
    }
    expect(titles.length, greaterThan(6));
    // Une semaine garde les mêmes défis du lundi au dimanche.
    expect(
      ids(DateTime(2027, 1, 4), ChallengePeriod.week),
      ids(DateTime(2027, 1, 10), ChallengePeriod.week),
    );
  });

  test('un défi passé se rattrape, un défi à venir ne compte pas', () async {
    final c = await container();
    final ctrl = c.read(progressProvider.notifier);
    final past = DateTime(today().year, today().month, today().day - 9);
    final future = DateTime(today().year, today().month, today().day + 1);
    for (final d in [past, future]) {
      ctrl.recordWin(
        GameSession.daily(GameKind.snap, d),
        const Duration(seconds: 40),
        perfect: false,
      );
    }
    final p = c.read(progressProvider);
    expect(p.isDailyDone(GameKind.snap, past), isTrue);
    expect(p.isDailyDone(GameKind.snap, future), isFalse);
    expect(p.isDailyDone(GameKind.snap, today()), isFalse);
  });

  test('prochain défi du jour : fait le tour et saute les terminés', () {
    final day = today();
    String id(GameKind k) => '${dateKey(day)}|${k.name}';
    const all = GameKind.ordered;
    final p = Progress(dailyDone: {id(all.last), id(all.first)});
    expect(p.nextDaily(all.last, day), all[1]);
    final full = Progress(dailyDone: {for (final k in all) id(k)});
    expect(full.nextDaily(all.first, day), isNull);
  });

  test('les anciennes récompenses versées sont oubliées', () async {
    final c = await container();
    final recent = 'd:${dateKey(dayBefore(today()))}:pebbles';
    final ctrl = c.read(progressProvider.notifier)
      ..restore(Progress(claimed: {'d:2020-01-01:pebbles', recent}));
    ctrl.recordWin(
      GameSession.free(GameKind.kings, Difficulty.easy, 'standard'),
      const Duration(seconds: 9),
      perfect: false,
    );
    final claimed = c.read(progressProvider).claimed;
    expect(claimed, contains(recent));
    expect(claimed, isNot(contains('d:2020-01-01:pebbles')));
  });

  test(
    'mise à jour en cours de journée : aujourd’hui compte comme joué',
    () async {
      // Progression écrite par la version précédente, sans compteurs variés.
      final day = dateKey(today()), week = dateKey(weekStart(today()));
      SharedPreferences.setMockInitialValues({
        ProgressController.storageKey: jsonEncode({
          'pebbles': 50,
          'lastPlay': day,
          'streak': 1,
          'dayKey': day,
          'dayEarned': 10,
          'weekKey': week,
          'weekEarned': 10,
          'weekWins': {'kings': 1},
        }),
      });
      final c = ProviderContainer(
        overrides: [
          prefsStoreProvider.overrideWithValue(await PrefsStore.open()),
        ],
      );
      addTearDown(c.dispose);
      for (var i = 0; i < 2; i++) {
        c
            .read(progressProvider.notifier)
            .recordWin(
              GameSession.free(GameKind.kings, Difficulty.easy, 'standard'),
              const Duration(seconds: 40),
              perfect: true,
            );
      }
      expect(c.read(progressProvider).weekCount(Tally.days, today()), 1);
    },
  );
}
