import '../progress/game_kind.dart';
import '../seed/daily_seed.dart';
import '../seed/prng.dart';
import 'difficulty.dart';

enum SessionType { free, daily }

/// Tout ce qu'il faut pour générer (et rejouer) une grille.
class GameSession {
  const GameSession({
    required this.kind,
    required this.type,
    required this.difficulty,
    required this.seed,
    required this.variant,
    this.twist = 'none',
    this.date,
    this.saved,
  });

  /// Relit [toJson] ; `null` si la session est illisible (jeu retiré…).
  static GameSession? fromJson(
    Map<String, dynamic> json, {
    Map<String, dynamic>? saved,
  }) {
    final kind = GameKind.byName(json['kind'] as String? ?? '');
    final date = DateTime.tryParse(json['date'] as String? ?? '');
    final seed = json['seed'];
    final daily = json['type'] == SessionType.daily.name;
    if (kind == null || seed is! int || (daily && date == null)) return null;
    return GameSession(
      kind: kind,
      type: daily ? SessionType.daily : SessionType.free,
      difficulty: Difficulty.values.firstWhere(
        (d) => d.name == json['difficulty'],
        orElse: () => Difficulty.medium,
      ),
      seed: seed,
      variant: json['variant'] as String? ?? kind.variants.first.id,
      twist: json['twist'] as String? ?? 'none',
      date: date,
      saved: saved,
    );
  }

  factory GameSession.free(
    GameKind kind,
    Difficulty difficulty,
    String variant, {
    String twist = 'none',
  }) => GameSession(
    kind: kind,
    type: SessionType.free,
    difficulty: difficulty,
    seed: mixSeed(DateTime.now().microsecondsSinceEpoch & 0x7FFFFFFF),
    variant: variant,
    twist: twist,
  );

  factory GameSession.daily(GameKind kind, DateTime date) {
    final seed = dailySeedFor(kind, date);
    // La variante du jour ne dépend que de la date : même grille pour tous.
    final variant = kind.variants[Prng(seed).nextInt(kind.variants.length)].id;
    return GameSession(
      kind: kind,
      type: SessionType.daily,
      difficulty: dailyDifficulty(date),
      seed: seed,
      variant: variant,
      date: date,
    );
  }

  final GameKind kind;
  final SessionType type;
  final Difficulty difficulty;
  final int seed;
  final String variant;

  /// Règle supplémentaire (`none` : aucune).
  final String twist;
  final DateTime? date;

  /// Partie à reprendre (voir `GameController.resume`), sinon `null`.
  final Map<String, dynamic>? saved;

  Map<String, dynamic> toJson() => {
    'kind': kind.name,
    'type': type.name,
    'difficulty': difficulty.name,
    'seed': seed,
    'variant': variant,
    'twist': twist,
    if (date != null) 'date': dateKey(date!),
  };

  /// La même grille avec la partie [saved] à reprendre, ou depuis le début.
  GameSession withSave(Map<String, dynamic>? saved) => GameSession(
    kind: kind,
    type: type,
    difficulty: difficulty,
    seed: seed,
    variant: variant,
    twist: twist,
    date: date,
    saved: saved,
  );

  bool get hasTwist => twist != 'none';

  /// « Croix · Tapis roulants ».
  String get modeLabel => [
    if (kind.hasVariants) kind.variant(variant).label,
    if (hasTwist) kind.twist(twist).label,
  ].join(' · ');

  /// « Défi du jour », ou « Défi du 31/12 » pour un jour rattrapé.
  String get _dailyLabel {
    final d = date;
    return d == null || dateKey(d) == dateKey(today())
        ? 'Défi du jour'
        : 'Défi du ${d.day}/${d.month.toString().padLeft(2, '0')}';
  }

  /// « Équilibré · Plan 2D », ou « Défi du jour · Calme ».
  String get subtitle => [
    if (type == SessionType.daily) _dailyLabel,
    difficulty.label,
    if (modeLabel.isNotEmpty) modeLabel,
  ].join(' · ');

  /// Le même, sans le mode (quand il est affiché à part).
  String get shortSubtitle => [
    if (type == SessionType.daily) _dailyLabel,
    difficulty.label,
  ].join(' · ');

  /// Session suivante proposée après une victoire.
  GameSession next() => switch (type) {
    SessionType.free => GameSession.free(
      kind,
      difficulty,
      variant,
      twist: twist,
    ),
    SessionType.daily => withSave(null),
  };
}
