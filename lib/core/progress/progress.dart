import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/difficulty.dart';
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
    this.dayTally = const {},
    this.weekTally = const {},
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
      weekWins: _counts(json['weekWins']),
      dayTally: _counts(json['dayTally']),
      weekTally: _counts(json['weekTally']),
      dailyDone: {...?(json['daily'] as List?)?.cast<String>()},
      claimed: {...?(json['claimed'] as List?)?.cast<String>()},
    );
  }

  static Map<String, int> _counts(Object? json) => {
    ...?(json as Map<String, dynamic>?)?.map((k, v) => MapEntry(k, v as int)),
  };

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

  /// Compteurs du jour [dayKey] et de la semaine [weekKey], pour les défis
  /// variés (voir [Tally]).
  final Map<String, int> dayTally;
  final Map<String, int> weekTally;

  /// Défis du jour terminés, sous la forme « aaaa-mm-jj|jeu ».
  final Set<String> dailyDone;

  /// Récompenses de défis déjà versées.
  final Set<String> claimed;

  GameStats stats(GameKind kind) => games[kind] ?? const GameStats();

  LevelInfo get level => playerLevel(xp);

  bool isDailyDone(GameKind kind, DateTime date) =>
      dailyDone.contains('${dateKey(date)}|${kind.name}');

  /// Prochain défi du [date] à faire, dans l'ordre du hub en repartant de
  /// [after] ; `null` quand ils sont tous terminés.
  GameKind? nextDaily(GameKind after, DateTime date) {
    const all = GameKind.ordered;
    final from = all.indexOf(after);
    for (var i = 1; i <= all.length; i++) {
      final kind = all[(from + i) % all.length];
      if (!isDailyDone(kind, date)) return kind;
    }
    return null;
  }

  int earnedOn(DateTime date) => dayKey == dateKey(date) ? dayEarned : 0;

  int earnedInWeekOf(DateTime date) =>
      weekKey == dateKey(weekStart(date)) ? weekEarned : 0;

  int winsInWeekOf(GameKind kind, DateTime date) =>
      weekKey == dateKey(weekStart(date)) ? weekWins[kind.name] ?? 0 : 0;

  int dayCount(String key, DateTime date) =>
      dayKey == dateKey(date) ? dayTally[key] ?? 0 : 0;

  int weekCount(String key, DateTime date) =>
      weekKey == dateKey(weekStart(date)) ? weekTally[key] ?? 0 : 0;

  int get freeHintsLeft => hintDate == dateKey(today())
      ? (freeHintsPerDay - hintsUsed).clamp(0, freeHintsPerDay)
      : freeHintsPerDay;

  /// Série encore valable aujourd'hui (grille terminée hier ou aujourd'hui).
  int get currentStreak {
    final t = today();
    return lastPlayDate == dateKey(t) || lastPlayDate == dateKey(dayBefore(t))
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
    Map<String, int>? dayTally,
    Map<String, int>? weekTally,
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
    dayTally: dayTally ?? this.dayTally,
    weekTally: weekTally ?? this.weekTally,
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
    'dayTally': dayTally,
    'weekTally': weekTally,
    'daily': dailyDone.toList(),
    'claimed': claimed.toList(),
  };
}

/// Clés des compteurs de [Progress.dayTally] et [Progress.weekTally].
abstract final class Tally {
  static const grids = 'grids';
  static const perfect = 'perfect';
  static const noHint = 'noHint';
  static const hard = 'hard';

  /// Jours joués (semaine seulement).
  static const days = 'days';

  /// Jeux différents.
  static const games = 'games';

  /// Grilles d'un jeu donné.
  static String game(GameKind kind) => 'game.${kind.name}';

  /// [old] après une grille de plus.
  static Map<String, int> add(
    Map<String, int> old,
    GameSession session, {
    required bool perfect,
    required bool hinted,
    required bool newDay,
  }) {
    final next = {...old};
    void bump(String key) => next[key] = (next[key] ?? 0) + 1;
    bump(grids);
    if (perfect) bump(Tally.perfect);
    if (!hinted) bump(noHint);
    if (session.difficulty.index >= Difficulty.hard.index) bump(hard);
    // Sans compteur (mise à jour de l'application en cours de journée),
    // aujourd'hui n'a pas encore été compté.
    if (newDay || !next.containsKey(days)) bump(days);
    final key = game(session.kind);
    if (!next.containsKey(key)) bump(games);
    bump(key);
    return next;
  }
}

/// Ce que rapporte une grille terminée.
class WinReward {
  const WinReward({
    this.pebbles = 0,
    this.xp = 0,
    this.bonus = 0,
    this.badges = const [],
    this.record = false,
  });

  /// Galets de la grille (difficulté + sans faute).
  final int pebbles;
  final int xp;

  /// Galets des défis terminés grâce à cette grille.
  final int bonus;

  /// Succès obtenus grâce à cette grille.
  final List<String> badges;

  /// Meilleur temps battu dans ce mode et cette difficulté.
  final bool record;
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
    int hints = 0,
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

    final yesterday = dateKey(dayBefore(now));
    final streak = p.lastPlayDate == day
        ? p.streak
        : p.lastPlayDate == yesterday
        ? p.streak + 1
        : 1;
    final sameWeek = p.weekKey == week;
    final sameDay = p.dayKey == day;
    final weekWins = sameWeek ? {...p.weekWins} : <String, int>{};
    weekWins[kind.name] = (weekWins[kind.name] ?? 0) + 1;

    Map<String, int> tally(Map<String, int> old) => Tally.add(
      old,
      session,
      perfect: perfect,
      hinted: hints > 0,
      newDay: !sameDay,
    );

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
      dayEarned: (sameDay ? p.dayEarned : 0) + earned,
      weekKey: week,
      weekEarned: (sameWeek ? p.weekEarned : 0) + earned,
      weekWins: weekWins,
      dayTally: tally(sameDay ? p.dayTally : const {}),
      weekTally: tally(sameWeek ? p.weekTally : const {}),
      // Le défi compte pour sa date : on peut rattraper un jour passé, ou
      // finir après minuit une grille commencée la veille.
      dailyDone:
          session.type == SessionType.daily &&
              session.date != null &&
              !session.date!.isAfter(now)
          ? {...p.dailyDone, '${dateKey(session.date!)}|${kind.name}'}
          : null,
    );

    // Défis terminés : leur récompense est versée une seule fois.
    var bonus = 0;
    // Une récompense ne peut plus être versée deux fois une fois sa période
    // passée : inutile de garder les anciennes (« d:aaaa-mm-jj:… »).
    final oldest = dateKey(DateTime(now.year, now.month, now.day - 14));
    final claimed = {
      for (final id in next.claimed)
        if (id.length > 12 && id.substring(2, 12).compareTo(oldest) >= 0) id,
    };
    for (final period in ChallengePeriod.values) {
      for (final c in challengesFor(next, period, now)) {
        if (c.done && claimed.add(c.id)) bonus += c.reward;
      }
    }
    next = next.copyWith(pebbles: next.pebbles + bonus, claimed: claimed);
    _save(next);
    final (:badges, :record) = statsController.recordWin(
      session: session,
      time: time,
      perfect: perfect,
      progress: next,
    );
    return WinReward(
      pebbles: earned,
      xp: xp,
      bonus: bonus,
      badges: badges,
      record: record,
    );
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
