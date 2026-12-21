import '../seed/daily_seed.dart';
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
  });

  final String id;
  final String title;
  final String subtitle;

  /// Jeu concerné, ou `null` pour un défi de galets.
  final GameKind? kind;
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
