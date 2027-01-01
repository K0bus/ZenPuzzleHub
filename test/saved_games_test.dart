import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_controller.dart';
import 'package:zen_puzzle_hub/core/engine/game_session.dart';
import 'package:zen_puzzle_hub/core/engine/saved_games.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/core/storage/prefs_store.dart';

class _Counter extends GameController {
  _Counter({this.print = 7});

  final int print;
  int value = 0;

  @override
  Hint computeHint() => const Hint('');

  @override
  int get fingerprint => print;

  @override
  Map<String, dynamic> saveState() => {'value': value};

  @override
  void restoreState(Map<String, dynamic> json) => value = json['value'] as int;

  void fail() => loseLife();
}

const _free = GameSession(
  kind: GameKind.kings,
  type: SessionType.free,
  difficulty: Difficulty.hard,
  seed: 42,
  variant: 'standard',
);

Future<PrefsStore> _store() async {
  SharedPreferences.setMockInitialValues({});
  return PrefsStore.open();
}

ProviderContainer _container(PrefsStore store) {
  final c = ProviderContainer(
    overrides: [prefsStoreProvider.overrideWithValue(store)],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  test('snapshot puis resume : même état, vies et erreurs', () {
    final a = _Counter()
      ..value = 5
      ..fail();
    final saved = jsonDecode(
      jsonEncode({...a.snapshot(), 'ms': 65000}),
    ) as Map<String, dynamic>;
    final b = _Counter();
    expect(b.resume(saved), isTrue);
    expect(b.resumed, isTrue);
    expect(b.value, 5);
    expect(b.lives, 2);
    expect(b.mistakes, 1);
    expect(b.elapsed.inSeconds, 65);
  });

  test('une autre grille ou une sauvegarde abîmée repart de zéro', () {
    final saved = (_Counter()..value = 5).snapshot();
    expect(_Counter(print: 8).resume(saved), isFalse);
    final broken = _Counter();
    expect(broken.resume({...saved, 'state': <String, dynamic>{}}), isFalse);
    expect(broken.resume({...saved, 'lives': 0}), isFalse);
    expect(broken.value, 0);
    expect(broken.resumed, isFalse);
  });

  test('le chrono suspendu ne compte plus', () async {
    final c = _Counter()..pauseClock();
    final at = c.elapsed;
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(c.elapsed, at);
    c.resumeClock();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(c.elapsed, greaterThan(at));
  });

  test('les parties survivent à un redémarrage', () async {
    final store = await _store();
    final date = DateTime(2027, 1, 1);
    final daily = GameSession.daily(GameKind.sudoku, date);
    _container(store).read(savedGamesProvider.notifier)
      ..save(_free, (_Counter()..value = 3).snapshot())
      ..save(daily, _Counter().snapshot());

    final games = _container(store).read(savedGamesProvider);
    final free = savedFreeGame(games, GameKind.kings)!;
    expect(free.session.toJson(), _free.toJson());
    expect((_Counter()..resume(free.session.saved)).value, 3);
    expect(savedDailyGame(games, GameKind.sudoku, date), isNotNull);
    expect(
      savedDailyGame(games, GameKind.sudoku, DateTime(2027, 1, 2)),
      isNull,
    );
  });

  test('discard ne touche pas une autre grille du même jeu', () async {
    final store = await _store();
    final c = _container(store);
    final saves = c.read(savedGamesProvider.notifier)
      ..save(_free, _Counter().snapshot());
    saves.discard(GameSession.free(GameKind.kings, Difficulty.easy, ''));
    expect(c.read(savedGamesProvider), hasLength(1));
    saves.discard(_free);
    expect(c.read(savedGamesProvider), isEmpty);
    expect(_container(store).read(savedGamesProvider), isEmpty);
  });
}
