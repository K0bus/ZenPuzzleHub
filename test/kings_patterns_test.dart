import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zen_puzzle_hub/core/storage/prefs_store.dart';
import 'package:zen_puzzle_hub/features/kings/state/kings_prefs.dart';

Future<ProviderContainer> container() async {
  final store = PrefsStore(await SharedPreferences.getInstance());
  final c = ProviderContainer(
    overrides: [prefsStoreProvider.overrideWithValue(store)],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  test('les motifs sont désactivés par défaut', () async {
    SharedPreferences.setMockInitialValues({});
    final c = await container();
    expect(c.read(kingsPatternsProvider), isFalse);
  });

  test('le réglage des motifs est mémorisé', () async {
    SharedPreferences.setMockInitialValues({});
    final c = await container();
    c.read(kingsPatternsProvider.notifier).toggle();
    expect(c.read(kingsPatternsProvider), isTrue);
    final again = await container();
    expect(again.read(kingsPatternsProvider), isTrue);
  });
}
