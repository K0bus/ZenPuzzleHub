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
  });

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

  bool get hasTwist => twist != 'none';

  /// « Croix · Tapis roulants ».
  String get modeLabel => [
    if (kind.hasVariants) kind.variant(variant).label,
    if (hasTwist) kind.twist(twist).label,
  ].join(' · ');

  /// « Équilibré · Plan 2D », ou « Défi du jour · Calme ».
  String get subtitle => [
    if (type == SessionType.daily) 'Défi du jour',
    difficulty.label,
    if (modeLabel.isNotEmpty) modeLabel,
  ].join(' · ');

  /// Le même, sans le mode (quand il est affiché à part).
  String get shortSubtitle => [
    if (type == SessionType.daily) 'Défi du jour',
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
    SessionType.daily => this,
  };
}
