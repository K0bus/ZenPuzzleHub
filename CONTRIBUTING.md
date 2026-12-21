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

## Ce que fait la CI

| Workflow | Quand | Rôle |
|---|---|---|
| `CI` | chaque PR et push sur `main` | format, analyse, tests + couverture, build APK arm64, lint et audit sécurité des workflows (actionlint, zizmor), revue des dépendances |
| `Titre de PR` | PR | vérifie le format Conventional Commits |
| `Labels de PR` | PR | pose le label du type (`feat`, `fix`…) pour les notes de release |
| `Release` | tag `vX.Y.Z` | APK + AAB signés, sommes SHA-256, attestation, GitHub Release |

Dependabot ouvre des PR groupées pour les paquets pub (hebdomadaire), Gradle et
les actions GitHub (mensuel).
