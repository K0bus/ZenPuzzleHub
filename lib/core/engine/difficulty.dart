enum Difficulty {
  easy('Calme', 5),
  medium('Équilibré', 10),
  hard('Défi', 20),
  expert('Maître', 40);

  const Difficulty(this.label, this.reward);

  final String label;

  /// Galets gagnés en terminant une grille de cette difficulté.
  final int reward;

  /// Points d'intensité affichés (1 à 4).
  int get dots => index + 1;

  /// Expérience gagnée en terminant une grille.
  int get xp => reward * 10;
}
