import 'package:material_ui/material_ui.dart';

import '../seed/daily_seed.dart';
import '../seed/prng.dart';
import 'game_kind.dart';
import 'progress.dart';

enum ChallengePeriod { day, week }

/// Un défi du jour ou de la semaine.
class Challenge {
  const Challenge({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.current,
    required this.target,
    required this.reward,
    this.kind,
    this.icon,
  });

  final String id;
  final String title;
  final String subtitle;

  /// Jeu concerné, ou `null` pour un défi de galets ou un défi varié.
  final GameKind? kind;

  /// Icône d'un défi varié.
  final IconData? icon;
  final int current;
  final int target;
  final int reward;

  bool get done => current >= target;
  double get ratio => (current / target).clamp(0, 1).toDouble();
}

const dailyPebbleGoal = 60;
const dailyPebbleReward = 15;
const dailyGameReward = 5;
const weeklyPebbleGoal = 400;
const weeklyPebbleReward = 80;
const weeklyGridsGoal = 15;
const weeklyGameReward = 40;

/// Défis variés tirés chaque jour et chaque semaine, et leur récompense.
const variedPerPeriod = 3;
const dailyVariedReward = 10;
const weeklyVariedReward = 30;

/// Modèle d'un défi varié : un compteur (voir [Tally]) et un objectif.
typedef _Varied = ({String tally, int target, String title, IconData icon});

List<_Varied> _dailyPool(GameKind star) => [
  (
    tally: Tally.games,
    target: 3,
    title: 'Trois jeux différents',
    icon: Icons.explore_outlined,
  ),
  (
    tally: Tally.perfect,
    target: 2,
    title: 'Deux grilles sans faute',
    icon: Icons.check_circle_outline_rounded,
  ),
  (
    tally: Tally.noHint,
    target: 3,
    title: 'Trois grilles sans indice',
    icon: Icons.lightbulb_outline_rounded,
  ),
  (
    tally: Tally.hard,
    target: 1,
    title: 'Une grille Défi ou Maître',
    icon: Icons.terrain_outlined,
  ),
  (
    tally: Tally.grids,
    target: 5,
    title: 'Cinq grilles',
    icon: Icons.grid_view_rounded,
  ),
  (
    tally: Tally.game(star),
    target: 2,
    title: 'Deux fois ${star.title}',
    icon: Icons.favorite_outline_rounded,
  ),
];

List<_Varied> _weeklyPool(GameKind star) => [
  (
    tally: Tally.days,
    target: 4,
    title: 'Jouer quatre jours',
    icon: Icons.event_available_outlined,
  ),
  (
    tally: Tally.games,
    target: 7,
    title: 'Sept jeux différents',
    icon: Icons.explore_outlined,
  ),
  (
    tally: Tally.perfect,
    target: 10,
    title: 'Dix grilles sans faute',
    icon: Icons.check_circle_outline_rounded,
  ),
  (
    tally: Tally.hard,
    target: 5,
    title: 'Cinq grilles Défi ou Maître',
    icon: Icons.terrain_outlined,
  ),
  (
    tally: Tally.noHint,
    target: 12,
    title: 'Douze grilles sans indice',
    icon: Icons.lightbulb_outline_rounded,
  ),
  (
    tally: Tally.game(star),
    target: 6,
    title: 'Six fois ${star.title}',
    icon: Icons.favorite_outline_rounded,
  ),
];

/// Défis variés de la période : tirés de la date, donc les mêmes pour tous.
List<Challenge> _varied(Progress p, ChallengePeriod period, DateTime date) {
  final day = period == ChallengePeriod.day;
  final key = day ? 'd:${dateKey(date)}' : 'w:${dateKey(weekStart(date))}';
  final rng = Prng(stableHash('varied:$key'));
  final star = rng.pick(GameKind.ordered);
  final pool = rng.shuffled(day ? _dailyPool(star) : _weeklyPool(star));
  return [
    for (final v in pool.take(variedPerPeriod))
      Challenge(
        id: '$key:+${v.tally}',
        title: v.title,
        subtitle: day ? "Aujourd'hui" : 'Cette semaine',
        icon: v.icon,
        current: day ? p.dayCount(v.tally, date) : p.weekCount(v.tally, date),
        target: v.target,
        reward: day ? dailyVariedReward : weeklyVariedReward,
      ),
  ];
}

List<Challenge> challengesFor(
  Progress p,
  ChallengePeriod period,
  DateTime date,
) {
  switch (period) {
    case ChallengePeriod.day:
      final key = 'd:${dateKey(date)}';
      return [
        Challenge(
          id: '$key:pebbles',
          title: 'Gagner $dailyPebbleGoal galets',
          subtitle: "Aujourd'hui",
          current: p.earnedOn(date),
          target: dailyPebbleGoal,
          reward: dailyPebbleReward,
        ),
        ..._varied(p, period, date),
        for (final kind in GameKind.ordered)
          Challenge(
            id: '$key:${kind.name}',
            title: kind.title,
            subtitle: 'Défi du jour · même grille pour tous',
            kind: kind,
            current: p.isDailyDone(kind, date) ? 1 : 0,
            target: 1,
            reward: dailyGameReward,
          ),
      ];
    case ChallengePeriod.week:
      final key = 'w:${dateKey(weekStart(date))}';
      return [
        Challenge(
          id: '$key:pebbles',
          title: 'Gagner $weeklyPebbleGoal galets',
          subtitle: 'Cette semaine',
          current: p.earnedInWeekOf(date),
          target: weeklyPebbleGoal,
          reward: weeklyPebbleReward,
        ),
        ..._varied(p, period, date),
        for (final kind in GameKind.ordered)
          Challenge(
            id: '$key:${kind.name}',
            title: kind.title,
            subtitle: '$weeklyGridsGoal grilles cette semaine',
            kind: kind,
            current: p.winsInWeekOf(kind, date),
            target: weeklyGridsGoal,
            reward: weeklyGameReward,
          ),
      ];
  }
}
