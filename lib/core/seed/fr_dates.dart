const _days = [
  'lundi',
  'mardi',
  'mercredi',
  'jeudi',
  'vendredi',
  'samedi',
  'dimanche',
];
const _months = [
  'janvier',
  'février',
  'mars',
  'avril',
  'mai',
  'juin',
  'juillet',
  'août',
  'septembre',
  'octobre',
  'novembre',
  'décembre',
];

/// « dimanche 13 décembre ».
String frenchDate(DateTime d) =>
    '${_days[d.weekday - 1]} ${d.day}${d.day == 1 ? 'er' : ''} '
    '${_months[d.month - 1]}';

/// « Décembre 2026 ».
String frenchMonthYear(DateTime d) {
  final m = _months[d.month - 1];
  return '${m[0].toUpperCase()}${m.substring(1)} ${d.year}';
}

/// « 1 h 05 », « 12 min », « 40 s ».
String frenchDuration(int seconds) {
  if (seconds >= 3600) {
    final m = (seconds % 3600) ~/ 60;
    return '${seconds ~/ 3600} h ${m.toString().padLeft(2, '0')}';
  }
  if (seconds >= 60) return '${seconds ~/ 60} min';
  return '$seconds s';
}

/// « 3:07 » pour un meilleur temps.
String clockTime(int seconds) =>
    '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
