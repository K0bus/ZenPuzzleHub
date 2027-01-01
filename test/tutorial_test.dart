import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/core/storage/prefs_store.dart';
import 'package:zen_puzzle_hub/core/tutorial/demo_kit.dart';
import 'package:zen_puzzle_hub/core/tutorial/game_tutorial.dart';
import 'package:zen_puzzle_hub/core/tutorial/tutorial_auto_open.dart';
import 'package:zen_puzzle_hub/core/tutorial/tutorial_prefs.dart';
import 'package:zen_puzzle_hub/core/tutorial/tutorial_registry.dart';
import 'package:zen_puzzle_hub/core/tutorial/tutorial_screen.dart';

Widget _host(Widget child, {bool reduce = false}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduce),
    child: Scaffold(body: child),
  ),
);

final _demoTutorial = GameTutorial(
  steps: [
    TutorialStep(
      title: 'Un',
      text: 'Premier texte.',
      restAt: 0.5,
      demo: (c, t) => Text('t=${t.toStringAsFixed(2)}', key: const Key('t')),
    ),
    const TutorialStep(title: 'Deux', text: 'Deuxième texte.'),
    const TutorialStep(title: 'Trois', text: 'Troisième texte.'),
  ],
);

void main() {
  group('registre', () {
    for (final kind in GameKind.values) {
      test('${kind.name} a un tutoriel complet', () {
        final t = tutorialFor(kind);
        expect(t.steps, isNotEmpty);
        for (final s in t.steps) {
          expect(s.title.trim(), isNotEmpty, reason: 'titre vide');
          expect(s.text.trim(), isNotEmpty, reason: 'texte vide');
          expect(s.title.length, lessThanOrEqualTo(25), reason: s.title);
          expect(s.text.length, lessThanOrEqualTo(200), reason: s.text);
          expect(s.restAt, inInclusiveRange(0, 1));
        }
      });
    }
  });

  for (final kind in GameKind.values) {
    testWidgets('${kind.name} : la démo tient dans son cadre', (tester) async {
      for (final step in tutorialFor(kind).steps) {
        final demo = step.demo;
        if (demo == null) continue;
        for (final t in [0.0, 0.25, step.restAt, 1.0]) {
          await tester.pumpWidget(
            _host(
              Center(
                child: SizedBox(
                  width: 316,
                  child: DemoStage(
                    child: Builder(builder: (context) => demo(context, t)),
                  ),
                ),
              ),
            ),
          );
          final stage = tester.getRect(find.byType(DemoStage)).deflate(4);
          // Une flèche libérée s'envole hors du cadre, c'est voulu.
          if (kind == GameKind.arrows) continue;
          for (final e in find.byType(DemoCell).evaluate()) {
            final cell = tester.getRect(find.byWidget(e.widget));
            expect(
              stage.contains(cell.topLeft) &&
                  stage.contains(cell.bottomRight - const Offset(.1, .1)),
              isTrue,
              reason: '« ${step.title} » à $t : $cell hors de $stage',
            );
          }
        }
      }
    });
  }

  testWidgets('demo_kit : grille, doigt et flèche se dessinent', (
    tester,
  ) async {
    for (final t in const [0.0, 0.4, 1.0]) {
      await tester.pumpWidget(
        _host(
          Center(
            child: SizedBox(
              width: 160,
              child: DemoGrid(
                rows: 3,
                cols: 3,
                cellChild: (r, c) => DemoLabel('${r + c}'),
                overlay: (cell, gap) => Stack(
                  children: [
                    DemoArrow(
                      from: demoCellCenter(0, 0, cell, gap),
                      to: demoCellCenter(2, 2, cell, gap),
                      progress: demoPhase(t, 0, 1),
                    ),
                    DemoFingerAt(
                      at: demoCellCenter(1, 1, cell, gap),
                      press: demoPhase(t, 0.2, 0.6),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    expect(tester.takeException(), isNull);
    expect(find.byType(DemoCell), findsNWidgets(9));
  });

  group('pager', () {
    testWidgets('navigue, Précédent, Compris', (tester) async {
      var done = 0;
      await tester.pumpWidget(
        _host(
          TutorialPager(
            kind: GameKind.sudoku,
            tutorial: _demoTutorial,
            onDone: () => done++,
          ),
        ),
      );
      expect(find.text('Un'), findsOneWidget);
      expect(find.text('Précédent'), findsNothing);
      expect(find.text('Passer'), findsOneWidget);

      await tester.tap(find.text('Suivant'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Deux'), findsOneWidget);

      await tester.tap(find.text('Précédent'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Un'), findsOneWidget);

      await tester.tap(find.text('Suivant'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Suivant'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Trois'), findsOneWidget);
      expect(find.text('Passer'), findsNothing);
      expect(done, 0);
      await tester.tap(find.text('Compris'));
      expect(done, 1);
    });

    testWidgets('Passer termine', (tester) async {
      var done = 0;
      await tester.pumpWidget(
        _host(
          TutorialPager(
            kind: GameKind.sudoku,
            tutorial: _demoTutorial,
            onDone: () => done++,
          ),
        ),
      );
      await tester.tap(find.text('Passer'));
      expect(done, 1);
    });

    testWidgets('la démo boucle', (tester) async {
      await tester.pumpWidget(
        _host(TutorialPager(kind: GameKind.sudoku, tutorial: _demoTutorial)),
      );
      String t() => tester.widget<Text>(find.byKey(const Key('t'))).data!;
      final before = t();
      await tester.pump(const Duration(milliseconds: 700));
      expect(t(), isNot(before));
    });

    testWidgets('réduire les animations fige la démo', (tester) async {
      await tester.pumpWidget(
        _host(
          TutorialPager(kind: GameKind.sudoku, tutorial: _demoTutorial),
          reduce: true,
        ),
      );
      expect(find.text('t=0.50'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('t=0.50'), findsOneWidget);
      // Plus aucune frame planifiée : rien ne tourne en boucle.
      expect(tester.hasRunningAnimations, isFalse);
      await tester.tap(find.text('Suivant'));
      await tester.pump();
      expect(find.text('Deux'), findsOneWidget);
    });
  });

  group('ouverture automatique', () {
    Future<PrefsStore> store() async {
      SharedPreferences.setMockInitialValues({});
      return PrefsStore.open();
    }

    Widget app(PrefsStore s) => ProviderScope(
      overrides: [prefsStoreProvider.overrideWithValue(s)],
      child: const MaterialApp(
        home: TutorialAutoOpen(
          kind: GameKind.flood,
          child: Scaffold(body: Text('jeu')),
        ),
      ),
    );

    testWidgets('une seule fois par jeu', (tester) async {
      final s = await store();
      await tester.pumpWidget(app(s));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Comment jouer ?'), findsOneWidget);
      expect(TutorialPrefs.seen(s, GameKind.flood), isTrue);
      expect(TutorialPrefs.seen(s, GameKind.sudoku), isFalse);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(app(s));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Comment jouer ?'), findsNothing);
    });
  });
}
