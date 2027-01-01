import '../engine/difficulty.dart';
import '../progress/game_kind.dart';
import 'prng.dart';

/// Clé de date stable (aaaa-mm-jj), en heure locale.
String dateKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

DateTime today() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}

/// La veille de [date], sans se tromper les jours de changement d'heure
/// (où une journée ne dure pas 24 h).
DateTime dayBefore(DateTime date) =>
    DateTime(date.year, date.month, date.day - 1);

int _dateNumber(DateTime d) => d.year * 10000 + d.month * 100 + d.day;

/// Graine du défi du jour : identique pour tous les joueurs à une date donnée.
int dailySeedFor(GameKind kind, DateTime date) =>
    mixSeed(_dateNumber(date) * 31 + kind.index * 7919);

/// Graine d'un niveau de progression.
int seedForLevel(GameKind kind, int level) =>
    mixSeed(1000003 * (kind.index + 1) + level * 7907);

/// Difficulté du défi du jour : douce en début de semaine, corsée le dimanche.
Difficulty dailyDifficulty(DateTime date) => switch (date.weekday) {
  DateTime.monday || DateTime.tuesday => Difficulty.easy,
  DateTime.wednesday || DateTime.thursday => Difficulty.medium,
  DateTime.friday || DateTime.saturday => Difficulty.hard,
  _ => Difficulty.expert,
};
