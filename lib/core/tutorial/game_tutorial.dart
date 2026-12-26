import 'package:material_ui/material_ui.dart';

/// Dessine la mini-démo d'une étape. [t] boucle de 0 à 1 (voir
/// [GameTutorial.loop]) ; quand l'utilisateur réduit les animations, [t] reste
/// figé sur [TutorialStep.restAt].
typedef TutorialDemoBuilder = Widget Function(BuildContext context, double t);

/// Une étape : titre court, une ou deux phrases, illustration facultative.
class TutorialStep {
  const TutorialStep({
    required this.title,
    required this.text,
    this.demo,
    this.restAt = 0.85,
  });

  /// Quelques mots (≈ 25 caractères au plus).
  final String title;

  /// Une à deux phrases, en français, tutoiement.
  final String text;

  /// Mini-démo animée (facultative). Voir `demo_kit.dart`.
  final TutorialDemoBuilder? demo;

  /// Valeur de `t` montrée quand les animations sont réduites : choisir
  /// l'instant où l'image est la plus parlante.
  final double restAt;
}

/// Le tutoriel d'un jeu : une suite d'étapes.
class GameTutorial {
  const GameTutorial({
    required this.steps,
    this.loop = const Duration(milliseconds: 3200),
  }) : assert(steps.length > 0);

  final List<TutorialStep> steps;

  /// Durée d'une boucle des démos (le `t` de [TutorialDemoBuilder]).
  final Duration loop;
}
