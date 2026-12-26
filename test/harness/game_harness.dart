import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_session.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/core/storage/prefs_store.dart';
import 'package:zen_puzzle_hub/core/widgets/game_scaffold.dart';
import 'package:zen_puzzle_hub/core/widgets/zen_ui.dart';
import 'package:zen_puzzle_hub/features/hub/game_routes.dart';

/// Tailles d'écran testées (en pixels logiques).
const screenSizes = <String, Size>{
  '320x568': Size(320, 568),
  '360x640': Size(360, 640),
  '411x891': Size(411, 891),
  'tablette': Size(800, 1280),
  'paysage': Size(780, 360),
};

/// Jeux couverts (le Tri de tubes a son propre jeu de tests).
final harnessKinds = GameKind.values.where((k) => k != GameKind.colorSort);

/// Fin de partie provoquée pendant l'exercice.
enum Ending {
  none,

  /// Victoire, puis on quitte au milieu de la célébration.
  winThenQuit,

  /// Défaite, puis on quitte au milieu de l'animation.
  loseThenQuit,

  /// Victoire, on laisse tout se terminer et on lance une nouvelle grille.
  winFull,

  /// Défaite, on laisse tout se terminer et on recommence.
  loseFull,
}

/// Joue une session : ouvre l'écran, tape, glisse, annule, recommence, quitte
/// en pleine animation, et échoue si la moindre exception est levée (dont les
/// débordements RenderFlex) ou si un timer reste actif.
Future<void> exerciseGame(
  WidgetTester tester, {
  required GameKind kind,
  required Difficulty difficulty,
  required String variant,
  String twist = 'none',
  required Size size,
  required double textScale,
  int seed = 1234,
  Ending ending = Ending.none,
}) async {
  final previous = FlutterError.onError;
  final errors = <FlutterErrorDetails>[];
  FlutterError.onError = errors.add;
  try {
    await _exercise(
      tester,
      kind: kind,
      difficulty: difficulty,
      variant: variant,
      twist: twist,
      size: size,
      textScale: textScale,
      seed: seed,
      ending: ending,
    );
  } finally {
    FlutterError.onError = previous;
  }
  final summaries = errors.map(_summary).toSet();
  final dump = Platform.environment['HARNESS_DUMP'];
  if (dump != null && summaries.isNotEmpty) {
    File(dump).writeAsStringSync(
      '${kind.title} ${size.width.toInt()}x${size.height.toInt()} ×$textScale '
      '${difficulty.name} $variant/$twist\n  ${summaries.join('\n  ')}\n',
      mode: FileMode.append,
    );
  }
  expect(
    summaries,
    isEmpty,
    reason:
        '${kind.title} ${difficulty.name} $variant/$twist '
        '${size.width.toInt()}x${size.height.toInt()} ×$textScale',
  );
}

Future<void> _exercise(
  WidgetTester tester, {
  required GameKind kind,
  required Difficulty difficulty,
  required String variant,
  String twist = 'none',
  required Size size,
  required double textScale,
  int seed = 1234,
  Ending ending = Ending.none,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  SharedPreferences.setMockInitialValues({});
  final store = await PrefsStore.open();
  final session = GameSession(
    kind: kind,
    type: SessionType.free,
    difficulty: difficulty,
    seed: seed,
    variant: variant,
    twist: twist,
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [prefsStoreProvider.overrideWithValue(store)],
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(
              robotoLoaded ? textScale : textScale * 0.5,
            ),
          ),
          child: child!,
        ),
        home: gameScreen(session),
      ),
    ),
  );
  for (var i = 0; i < 100; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
    if (find.text('Préparation de la grille…').evaluate().isEmpty) break;
  }
  expect(
    find.text('Préparation de la grille…'),
    findsNothing,
    reason: 'génération trop longue ou échouée',
  );
  await tester.pump(const Duration(milliseconds: 600));

  // Taps répartis sur toute la zone de jeu, puis glissés.
  final w = size.width, h = size.height;
  for (final fy in [0.30, 0.38, 0.46, 0.54, 0.62]) {
    for (final fx in [0.15, 0.3, 0.5, 0.7, 0.85]) {
      await tester.tapAt(Offset(w * fx, h * fy));
      await tester.pump(const Duration(milliseconds: 40));
    }
  }
  await tester.pump(const Duration(milliseconds: 400));
  for (final (a, b) in [
    (Offset(w * .2, h * .4), Offset(w * .8, h * .4)),
    (Offset(w * .5, h * .3), Offset(w * .5, h * .6)),
    (Offset(w * .2, h * .3), Offset(w * .7, h * .6)),
  ]) {
    await tester.dragFrom(a, b - a);
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.pump(const Duration(milliseconds: 400));

  // Outils : on touche chaque bouton visible sauf « Recommencer » et « Retour ».
  final tools = <String>{
    for (final e in find.byType(ToolButton).evaluate())
      if ((e.widget as ToolButton).label != 'Recommencer')
        (e.widget as ToolButton).label,
  };
  for (final label in tools) {
    final f = find.byWidgetPredicate(
      (w) => w is ToolButton && w.label == label,
    );
    if (f.evaluate().isEmpty) continue;
    await tester.tap(f.first, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 120));
  }
  await tester.pump(const Duration(milliseconds: 300));
  // Une seconde salve de taps après les outils (indices, notes, etc.).
  for (final fx in [0.25, 0.5, 0.75]) {
    await tester.tapAt(Offset(w * fx, h * 0.45));
    await tester.pump(const Duration(milliseconds: 60));
  }

  await _monkey(tester, size, Random(seed));

  if (ending != Ending.none) {
    await _endGame(tester, ending);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 10));
    return;
  }

  // Recommencer.
  final restart = find.byWidgetPredicate(
    (w) => w is ToolButton && w.label == 'Recommencer',
  );
  if (restart.evaluate().isNotEmpty) {
    await tester.tap(restart.first, warnIfMissed: false);
    for (var i = 0; i < 100; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 50));
      if (find.text('Préparation de la grille…').evaluate().isEmpty) break;
    }
    await tester.tapAt(Offset(w * .5, h * .45));
    await tester.pump(const Duration(milliseconds: 30));
    // Quitter en pleine animation.
    await tester.tapAt(Offset(w * .4, h * .4));
    await tester.pump(const Duration(milliseconds: 30));
  }
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 5));
  await tester.pump(const Duration(seconds: 5));
}

/// Première ligne de l'erreur + le widget fautif (fichier et ligne).
String _summary(FlutterErrorDetails e) {
  final first = e.exceptionAsString().split('\n').first;
  final deep = [
    e.toString(),
    ...?e.informationCollector?.call().map((n) => n.toStringDeep()),
  ].join('\n');
  final at = RegExp(r'package:zen_puzzle_hub/[^\s:]+:\d+').allMatches(deep);
  final where = at.map((m) => m.group(0)).toSet().take(3).join(', ');
  final widget = RegExp(r'relevant error-causing widget was:\s*\n\s*(.*)\n')
      .firstMatch(deep)
      ?.group(1);
  return '$first [$widget @ $where]';
}

/// Vrai quand Roboto est chargée ; sinon on rabat l'échelle du texte pour
/// compenser la largeur d'Ahem (environ 1,7× celle de Roboto).
bool robotoLoaded = false;

/// Charge Roboto (la police de l'app sur Android) depuis le cache du SDK
/// pour mesurer le texte comme sur appareil. Sans elle, les tests utilisent
/// la police Ahem, bien plus large : le harnais reste alors valable, en plus
/// strict.
Future<void> loadRoboto() async {
  robotoLoaded = false;
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null || Platform.environment['HARNESS_AHEM'] != null) return;
  final dir = '$root/bin/cache/artifacts/material_fonts';
  final loader = FontLoader('Roboto');
  var any = false;
  for (final f in ['Regular', 'Medium', 'Bold', 'Light']) {
    final file = File('$dir/Roboto-$f.ttf');
    if (!file.existsSync()) continue;
    final bytes = file.readAsBytesSync();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
    any = true;
  }
  if (any) {
    await loader.load();
    robotoLoaded = true;
  }
}

/// Force la fin de partie (le contrôleur est protégé : on passe par dynamic)
/// puis laisse jouer, ou non, les animations de fin.
Future<void> _endGame(WidgetTester tester, Ending ending) async {
  // Les taps au hasard ont pu gagner (ou quitter) la partie avant nous.
  final scaffold = find.byType(GameScaffold);
  if (scaffold.evaluate().isEmpty) return;
  final c = tester.widget<GameScaffold>(scaffold).controller;
  final won = ending == Ending.winThenQuit || ending == Ending.winFull;
  // ignore: avoid_dynamic_calls
  won ? (c as dynamic).win() : (c as dynamic).lose();
  // ignore: avoid_dynamic_calls
  (c as dynamic).notifyListeners();
  if (ending == Ending.winThenQuit || ending == Ending.loseThenQuit) {
    await tester.pump(const Duration(milliseconds: 700));
    return;
  }
  for (var i = 0; i < 60; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  final again = find.text(won ? 'Nouvelle grille' : 'Recommencer');
  if (again.evaluate().isNotEmpty) {
    await tester.tap(again.last, warnIfMissed: false);
    for (var i = 0; i < 100; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 50));
      if (find.text('Préparation de la grille…').evaluate().isEmpty) break;
    }
    await tester.pump(const Duration(milliseconds: 800));
  }
}

/// Une centaine de gestes au hasard (taps, appuis longs, glissés), séparés par
/// des durées variables, pour secouer les contrôleurs et les animations.
Future<void> _monkey(WidgetTester tester, Size size, Random rnd) async {
  Offset at() => Offset(
    size.width * (0.04 + rnd.nextDouble() * 0.92),
    // On évite l'en-tête (bouton retour) pour rester dans la partie.
    size.height * (0.14 + rnd.nextDouble() * 0.84),
  );
  for (var i = 0; i < 100; i++) {
    if (find.byType(GameScaffold).evaluate().isEmpty) return;
    switch (rnd.nextInt(5)) {
      case 0 || 1:
        await tester.tapAt(at());
      case 2:
        final g = await tester.startGesture(at());
        await tester.pump(const Duration(milliseconds: 600));
        await g.up();
      default:
        final from = at();
        final g = await tester.startGesture(from);
        for (var k = 0; k < 4; k++) {
          await g.moveBy(
            Offset(rnd.nextDouble() * 60 - 30, rnd.nextDouble() * 60 - 30),
          );
          await tester.pump(const Duration(milliseconds: 16));
        }
        await g.up();
    }
    await tester.pump(Duration(milliseconds: 16 + rnd.nextInt(400)));
  }
}
