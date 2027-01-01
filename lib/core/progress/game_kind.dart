import 'package:material_ui/material_ui.dart';

/// Une variante (mode ou disposition) d'un jeu.
class GameVariant {
  const GameVariant(
    this.id,
    this.label,
    this.description, {
    this.unlockLevel = 1,
  });

  final String id;
  final String label;

  /// Courte description affichée sous la vignette du mode.
  final String description;

  /// Niveau de progression à atteindre pour débloquer la variante en partie libre.
  final int unlockLevel;
}

enum GameKind {
  sudoku(
    title: 'Sudoku',
    tagline: 'Le grand classique, en plusieurs formes',
    rules: 'Remplis la grille : chaque chiffre une seule fois par ligne, colonne et zone.',
    winMessage: 'Chaque chiffre est à sa place. Respire.',
    loseMessage: "Ce n'est pas grave. On respire et on reprend ?",
    color: Color(0xFF6C9BD2),
    variants: [
      GameVariant('classic9', 'Classique', 'La grille de 9×9'),
      GameVariant('mini6', 'Mini', 'Une grille de 6×6'),
      GameVariant(
        'jigsaw6',
        'Formes 6×6',
        'Des zones irrégulières',
        unlockLevel: 3,
      ),
      GameVariant(
        'jigsaw9',
        'Formes 9×9',
        'Des zones irrégulières',
        unlockLevel: 5,
      ),
      GameVariant(
        'x9',
        'Croix en X',
        'Les diagonales comptent aussi',
        unlockLevel: 8,
      ),
      GameVariant(
        'knight9',
        'Cavalier',
        'Pas deux pareils à un saut',
        unlockLevel: 12,
      ),
    ],
  ),
  kings(
    title: 'Rois',
    tagline: 'Chaque roi a sa place',
    rules:
        'Place un roi par ligne, par colonne et par couleur. Deux rois ne se '
        'touchent jamais, même en diagonale.',
    winMessage: 'Aucun ne se touche. Respire.',
    loseMessage: 'Trop de rois mal placés. On respire et on reprend ?',
    color: Color(0xFFB98BD6),
  ),
  snap(
    title: 'Snap',
    tagline: 'Glisse de 1 au dernier numéro, sans oublier de case',
    rules:
        "Trace un seul trait sur toutes les cases, du 1 jusqu'au dernier "
        'numéro, en passant les numéros dans l’ordre.',
    winMessage: 'Toutes les cases sont reliées. Respire.',
    loseMessage:
        "Le trait s'est trop souvent coincé. On respire et on reprend ?",
    color: Color(0xFFF2A65A),
  ),
  pipes(
    title: 'Tuyaux',
    tagline: 'L’eau trouve toujours son chemin',
    rules:
        "Touche une tuile pour la tourner : relie la source à l'arrivée en "
        'traversant chaque étape marquée.',
    winMessage: "La source rejoint l'arrivée. Respire.",
    loseMessage: 'Tu as épuisé tes coups. On respire et on reprend ?',
    color: Color(0xFF4FB3BF),
  ),
  arrows(
    title: 'Flèches',
    tagline: 'Touche une flèche libre pour la retirer',
    rules: "Fais glisser chaque flèche hors du plateau, sans qu'une autre la bloque.",
    winMessage: 'Chaque flèche a retrouvé sa voie. Respire.',
    loseMessage: 'Trop de flèches bloquées. On respire et on reprend ?',
    color: Color(0xFFE57B7B),
    variants: [
      GameVariant('relief', 'Relief 3D', 'Flèches sur des cubes'),
      GameVariant('flat', 'Plan 2D', 'Flèches sur un plan'),
    ],
  ),
  mahjong(
    title: 'Mahjong',
    tagline: 'Des paires, du calme',
    rules:
        "Associe les tuiles libres identiques jusqu'à vider le plateau. Une "
        'tuile est libre si rien ne la couvre et qu’un de ses flancs est dégagé.',
    winMessage: 'Toutes les paires sont réunies. Respire.',
    loseMessage: 'Le plateau est bloqué. On respire et on reprend ?',
    color: Color(0xFF3FAE7A),
    twists: [
      GameVariant('none', 'Immobile', 'Les tuiles restent en place'),
      GameVariant(
        'belts',
        'Tapis roulants',
        'Deux rangées glissent à chaque paire',
        unlockLevel: 3,
      ),
    ],
    variants: [
      GameVariant('classic', 'Tortue', 'Le grand classique'),
      GameVariant('cross', 'Croix', 'Quatre bras et un cœur', unlockLevel: 2),
      GameVariant('pyramid', 'Pyramide', 'Un sommet à dégager'),
      GameVariant(
        'hexagon',
        'Hexagone',
        'Six côtés, trois étages',
        unlockLevel: 3,
      ),
      GameVariant(
        'letterH',
        'Lettre H',
        'Deux tours et un pont',
        unlockLevel: 5,
      ),
      GameVariant(
        'islands',
        'Deux îles',
        'Deux plateaux séparés',
        unlockLevel: 8,
      ),
    ],
  ),
  numberSum(
    title: 'Number Sum',
    tagline: 'Retirer le superflu',
    rules:
        'Retire des cases pour que chaque ligne et chaque colonne atteigne sa '
        'somme.',
    winMessage: 'Chaque somme est juste. Respire.',
    loseMessage: 'Trop de cases à tort. On respire et on reprend ?',
    color: Color(0xFFD9B44A),
  ),
  lights(
    title: 'Lumières',
    tagline: 'Éteins tout, une case après l’autre',
    rules:
        'Toucher une case inverse sa lumière et celle de ses quatre voisines. '
        'Éteins toute la grille.',
    winMessage: 'Tout est éteint. Respire.',
    loseMessage: 'On respire et on reprend ?',
    color: Color(0xFFF5C84B),
  ),
  slide(
    title: 'Taquin',
    tagline: 'Glisse les tuiles, retrouve l’ordre',
    rules:
        'Fais glisser les tuiles vers la case vide pour les remettre dans '
        "l'ordre, de 1 jusqu'à la dernière.",
    winMessage: 'Tout est remis en ordre. Respire.',
    loseMessage: 'On respire et on reprend ?',
    color: Color(0xFF8FA8E8),
    variants: [
      GameVariant('numbers', 'Chiffres', 'Des tuiles numérotées'),
      GameVariant('colors', 'Dégradé', 'Les couleurs te guident'),
    ],
  ),
  flood(
    title: 'Inondation',
    tagline: 'Une seule couleur, en peu de coups',
    rules:
        'Choisis une couleur : la zone du coin absorbe les cases voisines de '
        'cette couleur. Unifie toute la grille avant la fin des coups.',
    winMessage: 'Tout est d’une seule couleur. Respire.',
    loseMessage: 'Les coups sont épuisés. On respire et on reprend ?',
    color: Color(0xFF5BB5D9),
  ),
  binary(
    title: 'Binaire',
    tagline: 'Soleil et lune, en équilibre',
    rules:
        'Remplis la grille de soleils et de lunes : jamais plus de deux '
        'identiques à la suite, autant de chaque par ligne et par colonne, '
        'et aucune ligne ni colonne en double.',
    winMessage: 'Soleils et lunes en équilibre. Respire.',
    loseMessage: 'La grille est déséquilibrée. On respire et on reprend ?',
    color: Color(0xFF8A8FE8),
    variants: [
      GameVariant('classic', 'Classique', 'Soleils et lunes'),
      GameVariant(
        'signs',
        'Signes',
        '= même symbole, × symboles différents',
        unlockLevel: 3,
      ),
    ],
  ),
  tents(
    title: 'Tentes',
    tagline: 'Une tente au pied de chaque arbre',
    rules:
        'Place une tente à côté de chaque arbre (pas en diagonale). Deux '
        'tentes ne se touchent jamais, même en diagonale. Les nombres '
        'donnent les tentes par ligne et par colonne.',
    winMessage: 'Chaque arbre a son abri. Respire.',
    loseMessage: 'Le camp est un peu encombré. On respire et on reprend ?',
    color: Color(0xFF7DB36B),
  ),
  hashi(
    title: 'Ponts',
    tagline: 'Relier les îles, un pont à la fois',
    rules:
        'Relie les îles par des ponts droits, un ou deux au plus entre deux '
        'îles, sans croisement. Chaque île reçoit exactement son nombre de '
        'ponts, et toutes forment un seul réseau.',
    winMessage: 'Toutes les îles sont reliées. Respire.',
    loseMessage: 'On respire et on reprend ?',
    color: Color(0xFF5FB0A8),
  ),
  colorSort(
    title: 'Tri de tubes',
    tagline: 'Verse, trie, apaise',
    rules:
        'Touche un tube puis un autre pour verser la couche du dessus. Il faut '
        'une couleur identique au sommet, ou un tube vide, et de la place. '
        'Chaque tube doit finir plein d’une seule couleur.',
    winMessage: 'Chaque couleur a retrouvé son tube. Respire.',
    loseMessage: 'On respire et on reprend ?',
    color: Color(0xFF5B8DEF),
  ),
  nonogram(
    title: 'Nonogram',
    tagline: 'Une image cachée dans les nombres',
    rules:
        'Noircis les cases selon les nombres en bordure : chacun indique la '
        'longueur d’un bloc plein de la ligne ou de la colonne.',
    winMessage: 'L’image se dévoile. Respire.',
    loseMessage: 'On respire et on reprend ?',
    color: Color(0xFFD98BB0),
  ),
  parcels(
    title: 'Parcelles',
    tagline: 'Un jardin découpé, tout en douceur',
    rules:
        'Découpe le jardin en rectangles : chacun contient un seul nombre, '
        'égal à sa surface. Aucune case ne reste seule.',
    winMessage: 'Chaque parcelle a trouvé sa place. Respire.',
    loseMessage: 'On respire et on reprend ?',
    color: Color(0xFFB88A66),
  );

  const GameKind({
    required this.title,
    required this.tagline,
    required this.rules,
    required this.winMessage,
    required this.loseMessage,
    required this.color,
    this.variants = const [GameVariant('standard', 'Standard', '')],
    this.twists = const [],
  });

  final String title;
  final String tagline;
  final String rules;
  final String winMessage;
  final String loseMessage;
  final Color color;
  final List<GameVariant> variants;

  /// Règles supplémentaires au choix (Tapis roulants…), la première par défaut.
  final List<GameVariant> twists;

  bool get hasVariants => variants.length > 1;

  /// Ordre d'affichage dans le hub et les défis.
  static const ordered = [
    arrows,
    mahjong,
    kings,
    snap,
    pipes,
    numberSum,
    lights,
    slide,
    flood,
    sudoku,
    binary,
    tents,
    hashi,
    colorSort,
    nonogram,
    parcels,
  ];

  GameVariant twist(String id) =>
      twists.firstWhere((v) => v.id == id, orElse: () => twists.first);

  GameVariant variant(String id) =>
      variants.firstWhere((v) => v.id == id, orElse: () => variants.first);

  static GameKind? byName(String name) {
    for (final k in values) {
      if (k.name == name) return k;
    }
    return null;
  }
}
