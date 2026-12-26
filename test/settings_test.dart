import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zen_puzzle_hub/app.dart';
import 'package:zen_puzzle_hub/core/app_info.dart';
import 'package:zen_puzzle_hub/core/feedback/feedback_service.dart';
import 'package:zen_puzzle_hub/core/progress/progress.dart';
import 'package:zen_puzzle_hub/core/settings/app_settings.dart';
import 'package:zen_puzzle_hub/core/storage/prefs_store.dart';

Future<ProviderContainer> container([
  Map<String, Object> initial = const {},
]) async {
  SharedPreferences.setMockInitialValues(initial);
  final store = await PrefsStore.open();
  final c = ProviderContainer(
    overrides: [prefsStoreProvider.overrideWithValue(store)],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  test('valeurs par défaut', () async {
    final c = await container();
    final s = c.read(settingsProvider);
    expect(s.hapticsOn, isTrue);
    expect(s.hapticStrength, HapticStrength.normal);
    expect(s.reduceMotion, isFalse);
    expect(s.themeMode, ThemeMode.system);
    expect(s.textSize, TextSizeOption.normal);
    expect(c.read(shapesProvider), isFalse);
  });

  test('les réglages sont mémorisés et relus', () async {
    final c = await container();
    final n = c.read(settingsProvider.notifier);
    n.setHaptics(false);
    n.setHapticStrength(HapticStrength.light);
    n.setReduceMotion(true);
    n.setThemeMode(ThemeMode.dark);
    n.setTextSize(TextSizeOption.large);
    n.setShapes(true);
    final store = c.read(prefsStoreProvider);
    final c2 = ProviderContainer(
      overrides: [prefsStoreProvider.overrideWithValue(store)],
    );
    addTearDown(c2.dispose);
    final s = c2.read(settingsProvider);
    expect(s.hapticsOn, isFalse);
    expect(s.hapticStrength, HapticStrength.light);
    expect(s.reduceMotion, isTrue);
    expect(s.themeMode, ThemeMode.dark);
    expect(s.textSize, TextSizeOption.large);
    expect(c2.read(shapesProvider), isTrue);
  });

  test('JSON corrompu ou inconnu : retour aux valeurs par défaut', () {
    final s = AppSettings.fromJson({'theme': '??', 'textSize': 5});
    expect(s.themeMode, ThemeMode.system);
    expect(s.textSize, TextSizeOption.normal);
  });

  test('l’haptique suit les réglages', () async {
    final calls = <String>[];
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            calls.add(call.arguments as String);
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );
    final c = await container();
    final n = c.read(settingsProvider.notifier);

    Haptics.error();
    expect(calls.last, 'HapticFeedbackType.heavyImpact');
    n.setHapticStrength(HapticStrength.light);
    Haptics.error();
    expect(calls.last, 'HapticFeedbackType.mediumImpact');
    n.setHaptics(false);
    calls.clear();
    Haptics.tap();
    Haptics.success();
    expect(calls, isEmpty);
    n.setHaptics(true);
    n.setHapticStrength(HapticStrength.normal);
  });

  test('reset efface la progression mais pas les réglages', () async {
    final c = await container();
    c.read(settingsProvider.notifier).setShapes(true);
    final p = c.read(progressProvider.notifier);
    p.spendHint();
    expect(c.read(progressProvider).hintsUsed, 1);
    p.reset();
    expect(c.read(progressProvider).hintsUsed, 0);
    expect(c.read(prefsStoreProvider).readJson('progress.v2'), isNull);
    expect(c.read(shapesProvider), isTrue);
  });

  test('la version de app_info suit le pubspec', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('version: $appVersion+'));
  });

  testWidgets('animations réduites et texte appliqués via MediaQuery', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      SettingsController.key:
          '{"reduceMotion":true,"textSize":"large","theme":"dark"}',
    });
    final store = await PrefsStore.open();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [prefsStoreProvider.overrideWithValue(store)],
        child: const ZenPuzzleApp(),
      ),
    );
    final ctx = tester.element(find.text('Zen Puzzle Hub'));
    expect(MediaQuery.disableAnimationsOf(ctx), isTrue);
    expect(MediaQuery.textScalerOf(ctx).scale(10), closeTo(11.5, 0.001));
    expect(Theme.of(ctx).brightness, Brightness.dark);
  });

  testWidgets('écran Réglages : bascule et réinitialisation confirmée', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final store = await PrefsStore.open();
    final container = ProviderContainer(
      overrides: [prefsStoreProvider.overrideWithValue(store)],
    );
    addTearDown(container.dispose);
    container.read(progressProvider.notifier).spendHint();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const ZenPuzzleApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Réglages'), findsOneWidget);

    await tester.tap(find.text('Réduire les animations'));
    await tester.pumpAndSettle();
    expect(container.read(settingsProvider).reduceMotion, isTrue);

    await tester.scrollUntilVisible(
      find.text('Réinitialiser la progression'),
      200,
    );
    await tester.scrollUntilVisible(find.text('Aucune donnée collectée'), -200);
    await tester.scrollUntilVisible(
      find.text('Réinitialiser la progression'),
      200,
    );
    await tester.tap(find.text('Réinitialiser la progression'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(container.read(progressProvider).hintsUsed, 1);

    await tester.tap(find.text('Réinitialiser la progression'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Réinitialiser'));
    await tester.pumpAndSettle();
    expect(container.read(progressProvider).hintsUsed, 0);
  });
}
