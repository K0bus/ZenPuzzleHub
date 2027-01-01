import 'package:material_ui/material_ui.dart';

import 'game_kind.dart';
import 'stats.dart';

/// Un succès discret : jamais de pression, seulement un petit clin d'œil.
class Achievement {
  const Achievement({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.test,
  });

  final String id;
  final String title;
  final String description;
  final IconData icon;
  final bool Function(Stats s) test;
}

final badges = <Achievement>[
  Achievement(
    id: 'first_win',
    title: 'Premier pas',
    description: 'Terminer ta première grille.',
    icon: Icons.star_outline_rounded,
    test: (s) => s.totalWins >= 1,
  ),
  Achievement(
    id: 'perfect',
    title: 'Sans faute',
    description: 'Terminer une grille sans la moindre erreur.',
    icon: Icons.check_circle_outline_rounded,
    test: (s) => s.totalPerfect >= 1,
  ),
  Achievement(
    id: 'streak7',
    title: 'Sept jours',
    description: 'Une série de 7 jours (un jour de grâce par semaine).',
    icon: Icons.local_fire_department_outlined,
    test: (s) => s.bestStreak >= 7,
  ),
  Achievement(
    id: 'explorer',
    title: 'Curieux',
    description: 'Gagner au moins une fois à chaque jeu.',
    icon: Icons.explore_outlined,
    test: (s) => GameKind.ordered.every((k) => s.game(k).wins >= 1),
  ),
  Achievement(
    id: 'wins50',
    title: 'Cinquante grilles',
    description: 'Terminer 50 grilles.',
    icon: Icons.grid_view_rounded,
    test: (s) => s.totalWins >= 50,
  ),
  Achievement(
    id: 'expert',
    title: 'Maître',
    description: 'Terminer une grille en difficulté Maître.',
    icon: Icons.workspace_premium_outlined,
    test: (s) => s.hasBestAt('expert'),
  ),
  Achievement(
    id: 'daily_all',
    title: 'Journée pleine',
    description: 'Terminer tous les défis du jour en une journée.',
    icon: Icons.event_available_outlined,
    test: (s) => s.fullDays.isNotEmpty,
  ),
  Achievement(
    id: 'zen_hour',
    title: 'Une heure zen',
    description: 'Cumuler une heure de jeu apaisé.',
    icon: Icons.timer_outlined,
    test: (s) => s.totalSeconds >= 3600,
  ),
  Achievement(
    id: 'perfect25',
    title: 'Main sûre',
    description: 'Terminer 25 grilles sans erreur.',
    icon: Icons.verified_outlined,
    test: (s) => s.totalPerfect >= 25,
  ),
  Achievement(
    id: 'streak30',
    title: 'Trente jours',
    description: 'Une série de 30 jours (un jour de grâce par semaine).',
    icon: Icons.nights_stay_outlined,
    test: (s) => s.bestStreak >= 30,
  ),
  Achievement(
    id: 'wins200',
    title: 'Deux cents grilles',
    description: 'Terminer 200 grilles.',
    icon: Icons.apps_rounded,
    test: (s) => s.totalWins >= 200,
  ),
  Achievement(
    id: 'expert5',
    title: 'Grand maître',
    description: 'Terminer une grille Maître dans cinq jeux.',
    icon: Icons.diamond_outlined,
    test: (s) =>
        s.games.values.where((g) => g.best.containsKey('expert')).length >= 5,
  ),
  Achievement(
    id: 'zen_ten',
    title: 'Dix heures zen',
    description: 'Cumuler dix heures de jeu apaisé.',
    icon: Icons.self_improvement_outlined,
    test: (s) => s.totalSeconds >= 36000,
  ),
];

Achievement? badgeById(String id) {
  for (final b in badges) {
    if (b.id == id) return b;
  }
  return null;
}
