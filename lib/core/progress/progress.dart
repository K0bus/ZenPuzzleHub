import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/game_session.dart';
import '../engine/saved_games.dart';
import '../seed/daily_seed.dart';
import '../storage/prefs_store.dart';
import 'challenges.dart';
import 'game_kind.dart';
import 'stats.dart';

/// Un niveau et l'avancée vers le suivant.
class LevelInfo {
  const LevelInfo(this.level, this.current, this.needed);

  final int level;
  final int current;
  final int needed;

  double get ratio => needed == 0 ? 0 : current / needed;
}

/// Niveau d'un jeu : passer du niveau N au suivant demande N grilles.
LevelInfo gameLevel(int wins) {
  var level = 1, left = wins;
  while (left >= level) {
    left -= level;
    level++;
  }
  return LevelInfo(level, left, level);
}

/// Niveau du joueur : passer du niveau N au suivant demande 200·N − 100 XP.
LevelInfo playerLevel(int xp) {
  var level = 1, left = xp;
  while (left >= 200 * level - 100) {
    left -= 200 * level - 100;
    level++;
  }
  return LevelInfo(level, left, 200 * level - 100);
}

/// Statistiques d'un jeu.
class GameStats {
  const GameStats({this.wins = 0, this.bestSeconds});

  factory GameStats.fromJson(Map<String, dynamic> json) => GameStats(
    wins: json['wins'] as int? ?? 0,
    bestSeconds: json['best'] as int?,
  );

  final int wins;
  final int? bestSeconds;

  LevelInfo get level => gameLevel(wins);

  Map<String, dynamic> toJson() => {
    'wins': wins,
    if (bestSeconds != null) 'best': bestSeconds,
  };
}

/// Indices offerts chaque jour.
const freeHintsPerDay = 3;

/// Coût d'un indice une fois les indices offerts utilisés.
const hintCost = 10;

/// Bonus de galets pour une grille terminée sans erreur.
const perfectBonus = 2;

/// Lundi de la semaine de [date].
DateTime weekStart(DateTime date) =>
    DateTime(date.year, date.month, date.day - (date.weekday - 1));

/// Progression globale du joueur, gardée uniquement sur l'appareil.
class Progress {
  const Progress({
    this.games = const {},
    this.pebbles = 20,
    this.xp = 0,
    this.streak = 0,
    this.lastPlayDate,
    this.hintDate,
    this.hintsUsed = 0,
    this.dayKey,
    this.dayEarned = 0,
    this.weekKey,
    this.weekEarned = 0,
    this.weekWins = const {},
    this.dailyDone = const {},
    this.claimed = const {},
  });

  factory Progress.fromJson(Map<String, dynamic> json) {
    final games = <GameKind, GameStats>{};
    (json['games'] as Map<String, dynamic>? ?? {}).forEach((name, value) {
      final kind = GameKind.byName(name);
      if (kind != null) {
        games[kind] = GameStats.fromJson(value as Map<String, dynamic>);
      }
    });
    return Progress(
      games: games,
      pebbles: json['pebbles'] as int? ?? 20,
      xp: json['xp'] as int? ?? 0,
      streak: json['streak'] as int? ?? 0,
      lastPlayDate: json['lastPlay'] as String?,
      hintDate: json['hintDate'] as String?,
      hintsUsed: json['hintsUsed'] as int? ?? 0,
      dayKey: json['dayKey'] as String?,
      dayEarned: json['dayEarned'] as int? ?? 0,
      weekKey: json['weekKey'] as String?,
      weekEarned: json['weekEarned'] as int? ?? 0,
      weekWins: {
        ...?(json['weekWins'] as Map<String, dynamic>?)?.map(
          (k, v) => MapEntry(k, v as int),
        ),
      },
      dailyDone: {...?(json['daily'] as List?)?.cast<String>()},
      claimed: {...?(json['claimed'] as List?)?.cast<String>()},
    );
  }

  final Map<GameKind, GameStats> games;

  /// Galets : la monnaie des indices.
  final int pebbles;
  final int xp;

  /// Jours consécutifs avec au moins une grille terminée.
  final int streak;
  final String? lastPlayDate;

  final String? hintDate;
  final int hintsUsed;

  /// Galets gagnés le jour [dayKey] et la semaine commençant le [weekKey].
  final String? dayKey;
  final int dayEarned;
  final String? weekKey;
  final int weekEarned;

  /// Grilles terminées cette semaine, par jeu.
  final Map<String, int> weekWins;

  /// Défis du jour terminés, sous la forme « aaaa-mm-jj|jeu ».
  final Set<String> dailyDone;

  /// Récompenses de défis déjà versées.
  final Set<String> claimed;

  GameStats stats(GameKind kind) => games[kind] ?? const GameStats();

  LevelInfo get level => playerLevel(xp);

  bool isDailyDone(GameKind kind, DateTime date) =>
      dailyDone.contains('${dateKey(date)}|${kind.name}');

  int earnedOn(DateTime date) => dayKey == dateKey(date) ? dayEarned : 0;

  int earnedInWeekOf(DateTime date) =>
      weekKey == dateKey(weekStart(date)) ? weekEarned : 0;

  int winsInWeekOf(GameKind kind, DateTime date) =>
      weekKey == dateKey(weekStart(date)) ? weekWins[kind.name] ?? 0 : 0;

  int get freeHintsLeft => hintDate == dateKey(today())
      ? (freeHintsPerDay - hintsUsed).clamp(0, freeHintsPerDay)
      : freeHintsPerDay;

  /// Série encore valable aujourd'hui (grille terminée hier ou aujourd'hui).
  int get currentStreak {
    final t = today();
    return lastPlayDate == dateKey(t) ||
            lastPlayDate == dateKey(t.subtract(const Duration(days: 1)))
        ? streak
        : 0;
  }

  Progress copyWith({
    Map<GameKind, GameStats>? games,
    int? pebbles,
    int? xp,
    int? streak,
    String? lastPlayDate,
    String? hintDate,
    int? hintsUsed,
    String? dayKey,
    int? dayEarned,
    String? weekKey,
    int? weekEarned,
    Map<String, int>? weekWins,
    Set<String>? dailyDone,
    Set<String>? claimed,
  }) => Progress(
    games: games ?? this.games,
    pebbles: pebbles ?? this.pebbles,
    xp: xp ?? this.xp,
    streak: streak ?? this.streak,
    lastPlayDate: lastPlayDate ?? this.lastPlayDate,
    hintDate: hintDate ?? this.hintDate,
    hintsUsed: hintsUsed ?? this.hintsUsed,
    dayKey: dayKey ?? this.dayKey,
    dayEarned: dayEarned ?? this.dayEarned,
    weekKey: weekKey ?? this.weekKey,
    weekEarned: weekEarned ?? this.weekEarned,
    weekWins: weekWins ?? this.weekWins,
    dailyDone: dailyDone ?? this.dailyDone,
    claimed: claimed ?? this.claimed,
  );

  Map<String, dynamic> toJson() => {
    'games': {for (final e in games.entries) e.key.name: e.value.toJson()},
    'pebbles': pebbles,
    'xp': xp,
    'streak': streak,
    if (lastPlayDate != null) 'lastPlay': lastPlayDate,
    if (hintDate != null) 'hintDate': hintDate,
    'hintsUsed': hintsUsed,
    if (dayKey != null) 'dayKey': dayKey,
    'dayEarned': dayEarned,
    if (weekKey != null) 'weekKey': weekKey,
    'weekEarned': weekEarned,
    'weekWins': weekWins,
    'daily': dailyDone.toList(),
    'claimed': claimed.toList(),
  };
}

/// Ce que rapporte une grille terminée.
class WinReward {
  const WinReward({
    this.pebbles = 0,
    this.xp = 0,
    this.bonus = 0,
    this.badges = const [],
  });

  /// Galets de la grille (difficulté + sans faute).
  final int pebbles;
  final int xp;

  /// Galets des défis terminés grâce à cette grille.
  final int bonus;

  /// Succès obtenus grâce à cette grille.
  final List<String> badges;
}

class ProgressController extends Notifier<Progress> {
  static const storageKey = 'progress.v2';
  static const _key = storageKey;

  @override
  Progress build() {
    final json = ref.read(prefsStoreProvider).readJson(_key);
    return json == null ? const Progress() : Progress.fromJson(json);
  }

  /// Efface toute la progression (galets, XP, séries, défis, stats).
  /// Les réglages ne sont pas touchés.
  void reset() {
    state = const Progress();
    ref.read(prefsStoreProvider).remove(_key);
    ref.read(statsProvider.notifier).reset();
    ref.read(savedGamesProvider.notifier).clear();
  }

  void _save(Progress next) {
    state = next;
    ref.read(prefsStoreProvider).writeJson(_key, next.toJson());
  }

  /// Enregistre une victoire, verse les récompenses et les renvoie.
  WinReward recordWin(
    GameSession session,
    Duration time, {
    required bool perfect,
  }) {
    // Les stats doivent être chargées (et migrées) avant la première
    // écriture de la progression, qui est leur source de migration.
    final statsController = ref.read(statsProvider.notifier);
    final p = state;
    final now = today();
    final day = dateKey(now);
    final week = dateKey(weekStart(now));
    final kind = session.kind;
    final old = p.stats(kind);
    final seconds = time.inSeconds;
    final earned = session.difficulty.reward + (perfect ? perfectBonus : 0);
    final xp = session.difficulty.xp;

    final yesterday = dateKey(now.subtract(const Duration(days: 1)));
    final streak = p.lastPlayDate == day
        ? p.streak
        : p.lastPlayDate == yesterday
        ? p.streak + 1
        : 1;
    final sameWeek = p.weekKey == week;
    final weekWins = sameWeek ? {...p.weekWins} : <String, int>{};
    weekWins[kind.name] = (weekWins[kind.name] ?? 0) + 1;

    var next = p.copyWith(
      games: {
        ...p.games,
        kind: GameStats(
          wins: old.wins + 1,
          bestSeconds: old.bestSeconds == null || seconds < old.bestSeconds!
              ? seconds
              : old.bestSeconds,
        ),
      },
      pebbles: p.pebbles + earned,
      xp: p.xp + xp,
      streak: streak,
      lastPlayDate: day,
      dayKey: day,
      dayEarned: (p.dayKey == day ? p.dayEarned : 0) + earned,
      weekKey: week,
      weekEarned: (sameWeek ? p.weekEarned : 0) + earned,
      weekWins: weekWins,
      dailyDone:
          session.type == SessionType.daily &&
              session.date != null &&
              dateKey(session.date!) == day
          ? {...p.dailyDone, '$day|${kind.name}'}
          : null,
    );

    // Défis terminés : leur récompense est versée une seule fois.
    var bonus = 0;
    final claimed = {...next.claimed};
    for (final period in ChallengePeriod.values) {
      for (final c in challengesFor(next, period, now)) {
        if (c.done && claimed.add(c.id)) bonus += c.reward;
      }
    }
    next = next.copyWith(pebbles: next.pebbles + bonus, claimed: claimed);
    _save(next);
    final badges = statsController.recordWin(
      kind: kind,
      difficulty: session.difficulty,
      time: time,
      perfect: perfect,
      progress: next,
    );
    return WinReward(pebbles: earned, xp: xp, bonus: bonus, badges: badges);
  }

  /// Remplace la progression (import d'une sauvegarde).
  void restore(Progress next) => _save(next);

  /// Consomme un indice : offert (3 par jour), sinon payé en galets.
  /// Renvoie `false` s'il n'y a ni indice offert ni assez de galets.
  bool spendHint() {
    final p = state;
    final day = dateKey(today());
    if (p.freeHintsLeft > 0) {
      _save(
        p.copyWith(
          hintDate: day,
          hintsUsed: (p.hintDate == day ? p.hintsUsed : 0) + 1,
        ),
      );
      return true;
    }
    if (p.pebbles >= hintCost) {
      _save(p.copyWith(pebbles: p.pebbles - hintCost));
      return true;
    }
    return false;
  }
}

final progressProvider = NotifierProvider<ProgressController, Progress>(
  ProgressController.new,
);
