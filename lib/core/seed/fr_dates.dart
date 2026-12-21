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
