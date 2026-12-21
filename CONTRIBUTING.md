# Contribuer

Merci de l'intérêt ! Zen Puzzle Hub reste une app **calme et éthique** : pas de
publicité, pas de compte, pas de réseau, pas de collecte de données. Toute
contribution doit respecter cela.

## Flux de travail

1. Créer une branche depuis `main` : `feat/sudoku-4x4`, `fix/mahjong-blocage`…
2. Committer librement sur la branche.
3. Ouvrir une Pull Request vers `main`. **Le titre de la PR suit
   [Conventional Commits](https://www.conventionalcommits.org/fr/)** : il
   devient le message du commit unique sur `main` (squash merge).
4. La CI doit être verte (`CI OK` et `Conventional Commits`), puis merger.
   La branche est supprimée automatiquement.

`main` est protégée : pas de push direct, pas de force-push, historique
linéaire.

### Types de titre

| Type | Usage | Section des notes de release |
|---|---|---|
| `feat` | nouveau jeu, variante, fonctionnalité | Nouveautés |
| `fix` | correction de bug | Corrections |
| `perf` | performance (génération, rendu) | Performances |
| `refactor`, `style`, `test`, `docs` | sans effet visible | Autres |
| `build`, `ci`, `chore` | outillage, dépendances, CI | Autres |

Portée facultative, de préférence le jeu : `fix(mahjong): …`,
`feat(hub): …`. Sujet de préférence en minuscule, à l'impératif présent. Un `!` après le
type (`feat!:`) signale un changement cassant (ex. format de sauvegarde).

## Avant d'ouvrir la PR

```bash
dart format lib test
flutter analyze --fatal-infos
flutter test
```

- Un changement de moteur (`lib/features/<jeu>/engine/`) s'accompagne d'un
  test : les moteurs sont en Dart pur, déterministes par graine.
- Une nouvelle interaction a son retour haptique.
- Aucune permission Android ni dépendance réseau ne doit être ajoutée.
- Pas de ressource chargée chez un tiers sur le web (police, CDN) : un
  nouveau caractère hors alphabet latin s'ajoute à `tool/make_tile_font.py`
  ou à une police embarquée.

## Ce que fait la CI

| Workflow | Quand | Rôle |
|---|---|---|
| `CI` | chaque PR et push sur `main` | format, analyse, tests + couverture, build web, build APK arm64, lint et audit sécurité des workflows (actionlint, zizmor), revue des dépendances |
| `PR` | ouverture, édition, push d'une PR | vérifie le titre (Conventional Commits) puis pose le label du type pour les notes de release |
| `Auto-merge Dependabot` | PR Dependabot | active l'auto-merge sauf montée majeure |
| `Démo web` | push sur `main` touchant l'app | build web et publication sur [GitHub Pages](https://k0bus.github.io/ZenPuzzleHub/) |
| `Release` | tag `vX.Y.Z` sur un commit de `main` | APK + AAB signés, sommes SHA-256, attestation, GitHub Release |

Sur une PR, les tests et le build Android ne tournent que si l'app est
touchée (`lib/`, `test/`, `android/`, `web/`, `pubspec.*`…) : une PR de doc
se valide en quelques secondes. Sur `main`, tout tourne à chaque merge.

Checks requis pour merger : **`CI OK`** (agrège tous les jobs de `CI`) et
**`Conventional Commits`**. L'APK de test de chaque PR est téléchargeable
dans l'onglet *Actions* (7 jours).

Dependabot ouvre des PR groupées pour les paquets pub (hebdomadaire), Gradle et
les actions GitHub (mensuel).

Les PR Dependabot de version mineure ou corrective passent en **auto-merge** :
elles se mergent seules dès que `CI OK` et `Conventional Commits` sont verts.
Une montée majeure attend un merge manuel. Une nouvelle version n'est
proposée qu'après 7 jours (`cooldown`).
