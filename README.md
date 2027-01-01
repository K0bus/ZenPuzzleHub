# Zen Puzzle Hub

[![CI](https://github.com/K0bus/ZenPuzzleHub/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/K0bus/ZenPuzzleHub/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/K0bus/ZenPuzzleHub?include_prereleases&sort=semver)](https://github.com/K0bus/ZenPuzzleHub/releases)
[![Licence : GPL-3.0](https://img.shields.io/badge/licence-GPL--3.0-blue)](LICENSE)
![Flutter 3.50](https://img.shields.io/badge/Flutter-3.50-02569B?logo=flutter)
[![Démo web](https://img.shields.io/badge/démo-jouer_dans_le_navigateur-1DB98A)](https://k0bus.github.io/ZenPuzzleHub/)

Recueil de jeux de réflexion calmes. Sans publicité, sans compte, sans
connexion : tout reste sur l'appareil.

Ce dépôt est une **réécriture complète** de la version 0.1.0, dont le code
source avait été perdu. L'architecture, les jeux, les variantes et les textes
ont été reconstitués à partir de l'APK d'origine (voir `recovered/`).

## Jeux

| Jeu | Principe | Variantes |
|---|---|---|
| Sudoku | Chaque chiffre une fois par ligne, colonne et zone | Classique 9×9, Mini 6×6, Formes 6×6 et 9×9, Croix en X, Saut de cavalier |
| Rois | Un roi par ligne, colonne et couleur, jamais au contact | — |
| Snap | Un seul trait sur toutes les cases, du 1 au dernier numéro | — |
| Tuyaux | Tourner les tuiles pour relier la source à l'arrivée | Étapes obligatoires, coups limités |
| Flèches | Faire sortir chaque flèche (droite ou coudée) sans qu'une autre la bloque | Relief 3D (volumes en cubes), Plan 2D |
| Mahjong | Associer les tuiles libres identiques | Tortue, Croix, Pyramide, Hexagone, Lettre H, Deux îles ; règle Tapis roulants |
| Number Sum | Retirer des cases pour atteindre les sommes | — |
| Tri de tubes | Verser les couches de liquide jusqu'à un tube par couleur | Annuler, tube en renfort, formes pour les daltoniens |
| Parcelles | Découper le jardin en rectangles, chacun de la surface de son nombre | — |

Autour des jeux : niveaux par jeu, partie libre en 4 difficultés, défi du jour
(même grille pour tous, tirée d'une graine datée), série de jours, galets
(gagnés en jouant, dépensés en indices, un indice gratuit par jour), vies.

## Architecture

```
lib/
  core/        moteur commun (session, contrôleur, PRNG, graines), progression,
               stockage local, thème, widgets partagés
  features/
    hub/       accueil, fiche de jeu, défis, routes
    <jeu>/     engine/ (génération et règles, Dart pur, testé)
               state/  (contrôleur ChangeNotifier)
               ui/     (écran et rendu CustomPainter)
```

- Chaque générateur est déterministe à partir d'une graine (`Prng`, mulberry32)
  et tourne hors du fil d'affichage (`compute`).
- Sudoku, Rois, Number Sum et Parcelles garantissent une solution unique ; Flèches, Tuyaux
  et Mahjong sont construits à rebours pour être toujours solubles. Avec les
  tapis roulants, si le plateau se fige, les tuiles sont redistribuées
  gratuitement.
- État global (galets, niveaux, défis) : Riverpod + `shared_preferences`.

## Essayer

**[Démo web](https://k0bus.github.io/ZenPuzzleHub/)**, à jour de `main`, jouable dans le
navigateur. Tout est servi depuis GitHub Pages, polices et moteur de rendu
compris : aucune requête vers un tiers. La progression reste dans le
stockage local du navigateur. Les retours haptiques n'existent que sur
l'app Android.

## Installation

Télécharger l'APK de la dernière version dans
[Releases](https://github.com/K0bus/ZenPuzzleHub/releases). Chaque fichier est
accompagné de sa somme SHA-256 et d'une attestation de provenance GitHub :

```bash
gh attestation verify zen-puzzle-hub-<version>.apk --repo K0bus/ZenPuzzleHub
```

L'application ne demande aucune permission système, pas même l'accès à Internet.

## Développement

Prérequis : Flutter **3.50.3** (version fixée dans `pubspec.yaml`, la même
qu'en CI) et un JDK 17 pour Android.

```bash
flutter pub get
dart format lib test
flutter analyze
flutter test
flutter build apk --release
```

Contribuer : voir [CONTRIBUTING.md](CONTRIBUTING.md). Publier une version :
voir [docs/RELEASING.md](docs/RELEASING.md).

Signature locale : créer `android/key.properties` (non versionné)
avec `storeFile`, `storePassword`, `keyAlias`, `keyPassword`. Sans ce
fichier, la release est signée avec la clé de debug.

## Licence

[GPL-3.0](LICENSE). Toute version modifiée et distribuée doit rester libre,
sous la même licence.
