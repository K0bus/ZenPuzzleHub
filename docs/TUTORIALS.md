# Écrire le tutoriel d'un jeu

Chaque jeu a **un seul fichier** à modifier :
`lib/features/<jeu>/tutorial/<jeu>_tutorial.dart`, qui exporte
`GameTutorial <jeu>Tutorial()` (ex. `numberSumTutorial()` dans
`numbersum/tutorial/numbersum_tutorial.dart`). Le registre
`lib/core/tutorial/tutorial_registry.dart` l'importe déjà : **ne le modifie pas**,
ni aucun fichier partagé. Si un helper manque dans `demo_kit.dart`, écris-le
dans ton propre fichier (ou dans `tutorial/` de ton jeu).

Le tutoriel s'ouvre : via « Comment jouer ? » (fiche du jeu), via « ? » dans
l'en-tête de la partie, et automatiquement une fois à la toute première partie
(mémorisé en local, rien n'est envoyé).

## Modèle

```dart
GameTutorial(
  loop: Duration(milliseconds: 3200), // durée d'une boucle de démo
  steps: [TutorialStep(title:, text:, demo:, restAt:)],
)
```

- `demo` : `Widget Function(BuildContext, double t)`, `t` boucle de 0 à 1.
- `restAt` : valeur de `t` utilisée quand « réduire les animations » est actif
  (démo figée). Choisis l'instant le plus lisible (par défaut 0.85).
- Les démos doivent être **pures** : tout dérive de `t`, pas d'état ni de timer.

## Conventions

- **Étapes** : 3 à 5 (2 minimum). But → geste principal → règle piège → (astuce).
- **Titre** : 25 caractères max, sans point final.
- **Texte** : 1 à 2 phrases, ≈ 140 caractères max, français, **tutoiement**,
  ton calme et rassurant (« Touche une case… », jamais « Vous devez… »).
  Pas de jargon, pas de majuscules criardes, pas de points d'exclamation.
- **Démo** : petite (grille 3×3 à 5×5), 1 idée par étape, flat, couleurs du thème
  via `DemoColors.of(context)` (pas de couleur en dur sauf celle du jeu :
  `GameKind.<jeu>.color`). Pas d'ombre ni de dégradé.
- Les gestes sont mimés avec `DemoFingerAt` (le doigt appuie, l'onde se propage).
- Éthique : aucun réseau, aucun suivi, aucun texte culpabilisant.
- Accessibilité : une démo n'est jamais indispensable à la compréhension, le
  texte doit suffire.

## Outils (`lib/core/tutorial/demo_kit.dart`)

| Helper | Rôle |
| --- | --- |
| `demoPhase(t, from, to)` | progression adoucie 0→1 dans une fenêtre de `t` |
| `demoPulse(t, from, to)` | 0→1→0 dans une fenêtre |
| `demoLerp(a, b, t, from, to)` | déplacement d'un point |
| `DemoColors.of(context)` | couleurs du thème (`cell`, `accent`, `ink`…) |
| `DemoGrid` | grille `rows×cols`, `cellColor`, `cellChild`, `overlay` |
| `demoCellCenter(r, c, cell, gap)` | centre d'une case (pour doigt / flèche) |
| `DemoCell`, `DemoLabel` | case seule, texte dans une case |
| `DemoFingerAt` / `DemoFinger` | doigt avec onde de pression |
| `DemoArrow` | flèche qui se trace (`progress` 0→1) |

## Exemple complet (Lumières)

```dart
import 'package:material_ui/material_ui.dart';

import '../../../core/progress/game_kind.dart';
import '../../../core/tutorial/demo_kit.dart';
import '../../../core/tutorial/game_tutorial.dart';

GameTutorial lightsTutorial() => GameTutorial(
  steps: [
    TutorialStep(
      title: 'Éteindre la grille',
      text: 'Chaque case est allumée ou éteinte. Le but : tout éteindre.',
    ),
    TutorialStep(
      title: 'Une touche, cinq cases',
      text: 'Toucher une case inverse sa lumière et celle de ses quatre voisines.',
      restAt: 0.6,
      demo: (context, t) {
        final c = DemoColors.of(context);
        final pressed = demoPhase(t, 0.3, 0.5) > 0.5;
        bool on(int r, int col) {
          final near = (r - 1).abs() + (col - 1).abs() <= 1;
          return near ? !pressed : false;
        }
        return SizedBox(
          width: 150,
          child: DemoGrid(
            rows: 3,
            cols: 3,
            cellColor: (r, col) =>
                on(r, col) ? GameKind.lights.color : c.cell,
            overlay: (cell, gap) => Stack(children: [
              DemoFingerAt(
                at: demoCellCenter(1, 1, cell, gap),
                press: demoPhase(t, 0.3, 0.5),
                visible: t < 0.8,
              ),
            ]),
          ),
        );
      },
    ),
  ],
);
```

## Tests

- `flutter test test/tutorial_test.dart` vérifie pour **tous** les jeux : au moins
  une étape, titre et texte non vides, titre ≤ 25 caractères, texte ≤ 200.
- Ajoute (facultatif) un test de ta démo : construis-la avec
  `step.demo!(context, 0)` et `1`, `0.85` dans un `MaterialApp` et vérifie qu'elle
  ne lève pas d'exception sur petit écran (360×640).
- Avant la PR : `flutter analyze`, `dart format .`, `flutter test`.
