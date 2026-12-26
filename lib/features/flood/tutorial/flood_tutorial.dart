import '../../../core/progress/game_kind.dart';
import '../../../core/tutorial/game_tutorial.dart';

/// Tutoriel de flood — PLACEHOLDER : à remplacer (voir docs/TUTORIALS.md).
GameTutorial floodTutorial() => GameTutorial(
  steps: [
    TutorialStep(title: 'Le but', text: GameKind.flood.rules),
    const TutorialStep(
      title: 'À ton rythme',
      text: "Pas de chrono qui presse. L'indice est là si tu hésites.",
    ),
  ],
);
