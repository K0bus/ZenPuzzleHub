import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_session.dart';
import 'package:zen_puzzle_hub/core/progress/backup.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/core/progress/progress.dart';
import 'package:zen_puzzle_hub/core/progress/stats.dart';
import 'package:zen_puzzle_hub/core/progress/streak.dart';
import 'package:zen_puzzle_hub/core/seed/daily_seed.dart';
import 'package:zen_puzzle_hub/core/storage/prefs_store.dart';

Future<ProviderContainer> container([
  Map<String, Object> initial = const {},
]) async {
  SharedPreferences.setMockInitialValues(initial);
  final store = await PrefsStore.open();
  return ProviderContainer(
    overrides: [prefsStoreProvider.overrideWithValue(store)],
  );
}

void main() {
  test('les jeux joués passent devant, le reste garde son ordre', () {
    expect(const Stats().byPlays, GameKind.ordered);
    const stats = Stats(
      games: {
        GameKind.parcels: GameRecord(played: 2, wins: 2),
        GameKind.sudoku: GameRecord(played: 5, wins: 1),
        GameKind.tents: GameRecord(played: 2),
      },
    );
    final rest = [...GameKind.ordered]..removeWhere(stats.games.containsKey);
    final tied = [
      for (final k in GameKind.ordered)
        if (k == GameKind.parcels || k == GameKind.tents) k,
    ];
    expect(stats.byPlays, [GameKind.sudoku, ...tied, ...rest]);
  });

  group('série douce', () {
    test('aucun jour : zéro', () {
      final r = softStreak([], 100);
      expect(r.current, 0);
      expect(r.best, 0);
    });

    test('jours consécutifs, aujourd\'hui pas encore joué', () {
      expect(softStreak([97, 98, 99], 100).current, 3);
      expect(softStreak([98, 99, 100], 100).current, 3);
    });

    test('un jour manqué est pardonné', () {
      // 96, (97 manqué), 98, 99, 100
      final r = softStreak([96, 98, 99, 100], 100);
      expect(r.current, 4);
      expect(r.best, 4);
    });

    test('hier manqué : la série survit tant qu\'on rejoue aujourd\'hui', () {
      expect(softStreak([97, 98], 100).current, 2);
      // Après la grâce, la série continue en jouant aujourd'hui.
      expect(softStreak([97, 98, 100], 100).current, 3);
    });

    test('deux jours manqués d\'affilée rompent la série', () {
      expect(softStreak([95, 96, 97], 100).current, 0);
      final r = softStreak([95, 96, 97, 100], 100);
      expect(r.current, 1);
      expect(r.best, 3);
    });

    test('une seule grâce par semaine', () {
      // 90, 92 (grâce 91), 94 (91 déjà utilisée il y a 3 jours → rompu)
      expect(softStreak([90, 92, 94], 94).current, 1);
      // Sept jours plus tard la grâce est revenue.
      expect(softStreak([90, 92, 93, 94, 95, 96, 97, 99], 99).current, 8);
    });

    test('dayNumber ignore les changements d\'heure', () {
      final a = dayNumber(DateTime(2026, 3, 28));
      expect(dayNumber(DateTime(2026, 3, 29)), a + 1);
      expect(dayNumber(DateTime(2026, 3, 30)), a + 2);
    });
  });

  group('statistiques', () {
    test(
      'une victoire alimente jeu, temps, meilleur temps et badges',
      () async {
        final c = await container();
        final p = c.read(progressProvider.notifier);
        final reward = p.recordWin(
          GameSession.free(GameKind.sudoku, Difficulty.medium, 'classic9'),
          const Duration(seconds: 90),
          perfect: true,
        );
        final s = c.read(statsProvider);
        final g = s.game(GameKind.sudoku);
        expect(g.wins, 1);
        expect(g.played, 1);
        expect(g.perfect, 1);
        expect(g.seconds, 90);
        expect(g.best['medium'], 90);
        expect(s.activeDays, contains(dayNumber(today())));
        expect(reward.badges, containsAll(['first_win', 'perfect']));
        // Les badges ne sont accordés qu'une fois.
        final again = p.recordWin(
          GameSession.free(GameKind.sudoku, Difficulty.medium, 'classic9'),
          const Duration(seconds: 60),
          perfect: true,
        );
        expect(again.badges, isEmpty);
        expect(c.read(statsProvider).game(GameKind.sudoku).best['medium'], 60);
      },
    );

    test('une défaite compte comme jouée, sans victoire', () async {
      final c = await container();
      c
          .read(statsProvider.notifier)
          .recordLoss(GameKind.kings, const Duration(seconds: 30));
      final g = c.read(statsProvider).game(GameKind.kings);
      expect(g.played, 1);
      expect(g.wins, 0);
      expect(g.seconds, 30);
    });

    test('badge « curieux » : tous les jeux gagnés', () async {
      final c = await container();
      final p = c.read(progressProvider.notifier);
      var last = <String>[];
      for (final k in GameKind.ordered) {
        last = p
            .recordWin(
              GameSession.free(k, Difficulty.easy, k.variants.first.id),
              const Duration(seconds: 10),
              perfect: false,
            )
            .badges;
      }
      expect(last, contains('explorer'));
    });

    test('badge « maître » et journée pleine', () async {
      final c = await container();
      final p = c.read(progressProvider.notifier);
      final r = p.recordWin(
        GameSession.free(GameKind.kings, Difficulty.expert, 'classic'),
        const Duration(seconds: 10),
        perfect: false,
      );
      expect(r.badges, contains('expert'));
      var badges = <String>[];
      for (final k in GameKind.ordered) {
        badges = p
            .recordWin(
              GameSession.daily(k, today()),
              const Duration(seconds: 10),
              perfect: false,
            )
            .badges;
      }
      expect(badges, contains('daily_all'));
      expect(c.read(statsProvider).fullDays, contains(dayNumber(today())));
    });
  });

  group('migration', () {
    test('reprend l\'ancienne progression sans la modifier', () async {
      final day = dateKey(today());
      final legacy = Progress(
        games: const {GameKind.sudoku: GameStats(wins: 4, bestSeconds: 70)},
        streak: 3,
        lastPlayDate: day,
        dailyDone: {'$day|sudoku'},
        pebbles: 77,
      );
      final c = await container({'progress.v2': jsonEncode(legacy.toJson())});
      final s = c.read(statsProvider);
      expect(s.game(GameKind.sudoku).wins, 4);
      expect(s.activeDays.length, 3);
      expect(s.isUnlocked('first_win'), isTrue);
      expect(c.read(progressProvider).pebbles, 77);
      expect(c.read(progressProvider).stats(GameKind.sudoku).bestSeconds, 70);
      // Le résultat est persisté : une relecture ne migre plus.
      expect(c.read(prefsStoreProvider).readJson('stats.v1'), isNotNull);
    });

    test('première installation : tout est vide', () async {
      final c = await container();
      expect(c.read(statsProvider).totalWins, 0);
    });

    test('JSON de stats tolérant et aller-retour', () {
      final s = Stats.fromJson({
        'games': {
          'sudoku': {'wins': 2, 'played': 3},
          'inconnu': {'wins': 9},
        },
      });
      expect(s.game(GameKind.sudoku).wins, 2);
      expect(Stats.fromJson(s.toJson()).totalPlayed, 3);
    });
  });

  test('reset efface aussi les statistiques et leur clé', () async {
    final c = await container();
    c
        .read(progressProvider.notifier)
        .recordWin(
          GameSession.free(GameKind.sudoku, Difficulty.easy, 'classic9'),
          const Duration(seconds: 12),
          perfect: false,
        );
    expect(c.read(statsProvider).totalWins, 1);
    expect(c.read(prefsStoreProvider).readJson('stats.v1'), isNotNull);
    c.read(progressProvider.notifier).reset();
    expect(c.read(statsProvider).totalWins, 0);
    expect(c.read(statsProvider).unlocked, isEmpty);
    expect(c.read(prefsStoreProvider).readJson('stats.v1'), isNull);
  });

  group('sauvegarde', () {
    test('aller-retour export/import', () async {
      final c = await container();
      c
          .read(progressProvider.notifier)
          .recordWin(
            GameSession.free(GameKind.sudoku, Difficulty.easy, 'classic9'),
            const Duration(seconds: 12),
            perfect: false,
          );
      final text = encodeBackup(
        c.read(progressProvider),
        c.read(statsProvider),
        DateTime(2026, 12, 26),
      );
      final back = decodeBackup(text);
      expect(back.progress.pebbles, c.read(progressProvider).pebbles);
      expect(back.stats.game(GameKind.sudoku).wins, 1);

      final other = await container();
      other.read(progressProvider.notifier).restore(back.progress);
      other.read(statsProvider.notifier).restore(back.stats);
      expect(other.read(statsProvider).totalWins, 1);
    });

    test('fichiers invalides refusés', () {
      expect(
        () => decodeBackup('pas du json'),
        throwsA(isA<BackupException>()),
      );
      expect(
        () => decodeBackup('{"app":"autre"}'),
        throwsA(isA<BackupException>()),
      );
      expect(
        () => decodeBackup('{"app":"zenpuzzlehub","format":99}'),
        throwsA(isA<BackupException>()),
      );
      expect(
        () => decodeBackup('{"app":"zenpuzzlehub","format":1,"progress":3}'),
        throwsA(isA<BackupException>()),
      );
    });

    test('une sauvegarde sans stats est migrée', () {
      final back = decodeBackup(
        '{"app":"zenpuzzlehub","format":1,"progress":'
        '{"games":{"sudoku":{"wins":5}}}}',
      );
      expect(back.stats.game(GameKind.sudoku).wins, 5);
    });
  });

  test('record par mode et grilles par jour', () async {
    final c = await container();
    final p = c.read(progressProvider.notifier);
    WinReward play(String variant, int seconds) => p.recordWin(
      GameSession.free(GameKind.sudoku, Difficulty.easy, variant),
      Duration(seconds: seconds),
      perfect: true,
    );
    expect(play('classic9', 300).record, isFalse);
    // Un autre mode pose son propre temps : rien n'est battu.
    expect(play('mini6', 60).record, isFalse);
    expect(play('classic9', 300).record, isFalse);
    expect(play('classic9', 250).record, isTrue);

    final s = Stats.fromJson(
      jsonDecode(jsonEncode(c.read(statsProvider).toJson()))
          as Map<String, dynamic>,
    );
    final g = s.game(GameKind.sudoku);
    expect(g.modeBest['classic9|easy'], 250);
    expect(g.modeBest['mini6|easy'], 60);
    expect(g.best['easy'], 60);
    expect(g.average, 228);
    expect(s.winsOn(today()), 4);
    expect(s.winsOn(dayBefore(today())), 0);
  });

  test('une victoire s’ajoute à un jour connu seulement comme joué', () async {
    // Stats écrites par la version précédente, sans compteur par jour.
    final c = await container({
      StatsController.key: jsonEncode({
        'v': 1,
        'days': [dayNumber(today())],
      }),
    });
    addTearDown(c.dispose);
    expect(c.read(statsProvider).winsOn(today()), 1);
    c
        .read(progressProvider.notifier)
        .recordWin(
          GameSession.free(GameKind.kings, Difficulty.easy, 'standard'),
          const Duration(seconds: 40),
          perfect: true,
        );
    expect(c.read(statsProvider).winsOn(today()), 2);
  });
}
