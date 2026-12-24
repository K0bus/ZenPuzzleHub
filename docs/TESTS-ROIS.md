# Rois : récap des tests à faire (visibilité et animations)

Périmètre : la PR `feat(kings)` (couronne lisible, animations de pose, ronds en
cascade, halos, liaison des conflits, vague de victoire, indice qui respire,
motifs d'accessibilité).

## Déjà vérifié

| Quoi | Comment | Résultat |
|---|---|---|
| Format | `dart format --set-exit-if-changed lib test` | OK |
| Analyse | `flutter analyze --fatal-infos` | OK |
| Tests auto | `flutter test` (97 tests, dont 7 nouveaux sur les effets, 2 motifs, 1 conflits) | OK |
| Build web | `flutter build web --release` | OK |
| Démo web (navigateur) | grille Calme : pose d'un roi, erreur, indice, motifs, victoire | OK, aucune erreur console |

## À faire sur téléphone (APK de la PR ou du merge sur `main`)

À faire sur un vrai appareil Android : le ressenti et les performances ne se
jugent pas dans un navigateur de bureau.

### 1. Lisibilité
- [ ] La couronne se lit sur **chaque** couleur de zone (surtout la plus
      sombre, le brun-gris) en thème sombre **et** clair.
- [ ] Le disque clair derrière la couronne ne gêne pas la lecture des zones
      voisines.
- [ ] Les cases exclues sont éclaircies et les cases encore libres ressortent.
- [ ] Taille 5×5, 6×6, 7×7 et 8×8 : couronne et ronds restent proportionnés.
- [ ] Plein soleil / luminosité basse : le contraste reste suffisant.

### 2. Pose d'un roi
- [ ] Le roi tombe avec un petit rebond, puis une onde part de la case.
- [ ] Les ronds apparaissent en cascade depuis le roi (plus près = plus tôt).
- [ ] Le haptique de pose se déclenche au bon moment (pas de décalage net).
- [ ] Un roi bien posé ne se retire pas (le toucher ne fait rien).
- [ ] Une touche simple pose un repère, une seconde touche le retire.
- [ ] Une double touche rapide (< 0,3 s) sur une case pose le roi, sans
      avoir à toucher le repère d'abord ; un roi refusé laisse un repère
      retirable et coûte une vie.
- [ ] Double touche sur une case exclue ou sur un roi : rien ne se passe.
- [ ] Poser un roi par appui long fonctionne comme par double touche.
- [ ] Poser vite plusieurs rois à la suite : pas d'à-coup, pas d'animation
      bloquée ou figée à moitié.

### 3. Halos de ligne, colonne et couleur
- [ ] Poser un roi fait balayer un halo clair sur sa ligne, sa colonne et sa
      couleur.
- [ ] Pas de halo à la dernière pose (la victoire prend le relais).

### 4. Erreurs
- [ ] Roi refusé : couronne rouge qui tremble et s'efface, case rougie.
- [ ] Roi refusé **pour conflit** (même ligne, colonne, couleur ou contact) :
      un trait rouge relie la case aux rois qui la gênent, avec un cercle
      autour d'eux.
- [ ] Roi refusé **sans conflit** (mauvaise case pour la solution) : pas de
      trait, juste la secousse et le message.
- [ ] Erreur répétée sur la même case : la secousse se rejoue à chaque fois.
- [ ] Le trait disparaît quand on pose un roi valable ou qu'on retire le roi
      concerné.
- [ ] Dernière vie perdue : la carte « Une pause » apparaît tout de suite
      (sans attendre la vague de victoire).

### 5. Indice
- [ ] Les cases ciblées respirent doucement (cycle d'environ 1,6 s).
- [ ] Fermer l'indice (croix) ou poser un roi arrête la respiration.
- [ ] Pendant l'indice, la batterie ne chauffe pas anormalement (laisser
      l'indice affiché une minute).

### 6. Victoire
- [ ] Vague de pulsations du roi de la 1re ligne au dernier, avec ondes.
- [ ] La carte « Bien joué » arrive après la vague (environ 1 s), pas avant.
- [ ] Les stats (temps, galets, XP) sont justes et la récompense n'est
      comptée qu'une fois.
- [ ] « Nouvelle grille » et « Accueil » fonctionnent pendant et après la
      carte.
- [ ] Quitter l'écran pendant la vague : pas de plantage ni d'erreur.

### 7. Motifs d'accessibilité
- [ ] Le bouton « Motifs » apparaît sous le plateau et s'allume quand actif.
- [ ] Chaque zone a un motif **différent** (8 motifs) ; deux zones voisines ne
      se confondent pas.
- [ ] Les motifs se prolongent d'une case à l'autre dans une même zone.
- [ ] Le réglage est mémorisé : fermer l'app, la rouvrir, relancer une partie
      de Rois.
- [ ] Avec motifs : couronne, ronds et halos restent lisibles.
- [ ] Simulation de daltonisme (réglage développeur Android > « Simuler un
      espace colorimétrique » : deutéranomalie, protanomalie, tritanomalie) :
      on distingue toutes les zones.

### 8. Accessibilité système
- [ ] « Supprimer les animations » activé (Paramètres > Accessibilité) :
      aucun mouvement (pas de chute, d'onde, de halo, de secousse, ni de
      respiration d'indice), l'état final s'affiche directement, et la carte de
      victoire apparaît sans délai.
- [ ] Même chose avec « Réduire les animations » activé puis désactivé en
      cours de partie.
- [ ] Taille de police agrandie : le bouton « Motifs » ne casse pas la ligne
      d'outils.

### 9. Performances
- [ ] Fluidité sur un appareil modeste : grille 8×8 (Maître), poser un roi
      déclenche cascade + halos + ondes sans chute de fréquence d'images.
- [ ] Glisser rapidement le doigt pour poser des repères : pas de latence.
- [ ] Après les animations, l'écran revient au repos (pas de consommation
      CPU continue) hors indice affiché.

### 10. Non-régression
- [ ] Les autres jeux (Sudoku, Flèches, Mahjong, Snap, Tuyaux, Number Sum)
      s'ouvrent et se terminent normalement : la carte de fin n'est pas
      retardée (seul Rois a un délai de victoire).
- [ ] Défis quotidiens et grille du jour de Rois : gagner met à jour
      progression, galets et série.
- [ ] Rotation de l'écran, mise en veille et retour à l'app en pleine partie.
- [ ] Mode sombre et mode clair sur tout l'écran de Rois.

## Pistes si un test échoue

- Animation qui ne s'arrête pas : vérifier `KingsEffects` (`_continuous`,
  `_until`) dans [kings_effects.dart](../lib/features/kings/ui/kings_effects.dart).
- Carte de fin trop tôt ou trop tard : `winDelay` dans
  [kings_screen.dart](../lib/features/kings/ui/kings_screen.dart) et
  `GameScaffold`.
- Motifs illisibles : opacité et épaisseur dans `_paintPattern`.
