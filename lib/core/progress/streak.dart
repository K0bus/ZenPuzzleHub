/// Numéro de jour stable (insensible aux changements d'heure).
int dayNumber(DateTime d) =>
    DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(1970)).inDays;

/// Nombre de jours sans pénalité entre deux jours de jeu : un jour de grâce.
const graceSpacing = 7;

/// Résultat du calcul de série.
class StreakResult {
  const StreakResult({required this.current, required this.best});

  /// Série en cours (0 si elle est rompue).
  final int current;

  /// Plus longue série jamais atteinte.
  final int best;
}

/// Série « douce » : un jour manqué ne casse rien, à raison d'un jour de grâce
/// par semaine. Deux jours manqués d'affilée (ou un second jour manqué avant
/// que la grâce ne soit revenue) remettent la série à un.
///
/// [days] : numéros de jour (voir [dayNumber]) où au moins une grille a été
/// terminée. [today] : numéro du jour courant. Ne pas avoir encore joué
/// aujourd'hui n'est jamais compté comme un jour manqué.
StreakResult softStreak(Iterable<int> days, int today) {
  final sorted = days.toSet().toList()..sort();
  if (sorted.isEmpty) return const StreakResult(current: 0, best: 0);
  var streak = 0, best = 0;
  int? last, lastGrace;
  bool graceFree(int missed) =>
      lastGrace == null || missed - lastGrace >= graceSpacing;
  for (final d in sorted) {
    if (last == null) {
      streak = 1;
    } else if (d - last == 1) {
      streak++;
    } else if (d - last == 2 && graceFree(d - 1)) {
      lastGrace = d - 1;
      streak++;
    } else {
      streak = 1;
      lastGrace = null;
    }
    last = d;
    if (streak > best) best = streak;
  }
  final gap = today - last!;
  final alive =
      gap <= 1 || // aujourd'hui pas encore joué : rien n'est manqué
      (gap == 2 && graceFree(last + 1));
  return StreakResult(current: alive ? streak : 0, best: best);
}
