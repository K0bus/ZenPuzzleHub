import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/game_session.dart';
import '../seed/daily_seed.dart';
import '../storage/prefs_store.dart';
import 'badges.dart';
import 'game_kind.dart';
import 'progress.dart';
import 'streak.dart';

/// Statistiques détaillées d'un jeu.
class GameRecord {
  const GameRecord({
    this.played = 0,
    this.wins = 0,
    this.perfect = 0,
    this.seconds = 0,
    this.best = const {},
    this.modeBest = const {},
  });

  factory GameRecord.fromJson(Map<String, dynamic> json) => GameRecord(
    played: json['played'] as int? ?? 0,
    wins: json['wins'] as int? ?? 0,
    perfect: json['perfect'] as int? ?? 0,
    seconds: json['seconds'] as int? ?? 0,
    best: _times(json['best']),
    modeBest: _times(json['modeBest']),
  );

  static Map<String, int> _times(Object? json) => {
    ...?(json as Map<String, dynamic>?)?.map((k, v) => MapEntry(k, v as int)),
  };

  /// Parties terminées (gagnées ou perdues).
  final int played;
  final int wins;
  final int perfect;

  /// Temps passé sur les grilles terminées.
  final int seconds;

  /// Meilleur temps (en secondes) par difficulté ([Difficulty.name]).
  final Map<String, int> best;

  /// Meilleur temps par mode et difficulté (voir [modeKey]) : un Mini 6×6 et
  /// une grille 9×9 ne se comparent pas.
  final Map<String, int> modeBest;

  static String modeKey(String variant, String twist, String difficulty) =>
      twist == 'none' ? '$variant|$difficulty' : '$variant+$twist|$difficulty';

  /// Durée moyenne d'une partie terminée, en secondes.
  int? get average => played == 0 ? null : (seconds / played).round();

  GameRecord copyWith({
    int? played,
    int? wins,
    int? perfect,
    int? seconds,
    Map<String, int>? best,
    Map<String, int>? modeBest,
  }) => GameRecord(
    played: played ?? this.played,
    wins: wins ?? this.wins,
    perfect: perfect ?? this.perfect,
    seconds: seconds ?? this.seconds,
    best: best ?? this.best,
    modeBest: modeBest ?? this.modeBest,
  );

  Map<String, dynamic> toJson() => {
    'played': played,
    'wins': wins,
    'perfect': perfect,
    'seconds': seconds,
    'best': best,
    'modeBest': modeBest,
  };
}

/// Statistiques et succès. Stockés à part de [Progress] (clé `stats.v1`) pour
/// ne pas toucher aux données existantes.
class Stats {
  const Stats({
    this.games = const {},
    this.activeDays = const {},
    this.unlocked = const {},
    this.fullDays = const {},
    this.dayWins = const {},
  });

  /// Version du format stocké ; à incrémenter avec une migration.
  static const version = 1;

  factory Stats.fromJson(Map<String, dynamic> json) {
    final games = <GameKind, GameRecord>{};
    (json['games'] as Map<String, dynamic>? ?? {}).forEach((name, value) {
      final kind = GameKind.byName(name);
      if (kind != null) {
        games[kind] = GameRecord.fromJson(value as Map<String, dynamic>);
      }
    });
    return Stats(
      games: games,
      activeDays: {...?(json['days'] as List?)?.cast<int>()},
      unlocked: {
        ...?(json['badges'] as Map<String, dynamic>?)?.map(
          (k, v) => MapEntry(k, v as String),
        ),
      },
      fullDays: {...?(json['fullDays'] as List?)?.cast<int>()},
      dayWins: {
        ...?(json['dayWins'] as Map<String, dynamic>?)?.map(
          (k, v) => MapEntry(int.tryParse(k) ?? 0, v as int),
        ),
      },
    );
  }

  /// Reprend l'historique d'une progression antérieure à `stats.v1` : les
  /// victoires, meilleurs temps, jours actifs et défis du jour sont conservés.
  /// Les badges déjà mérités sont accordés sans fanfare.
  factory Stats.migrate(Progress p) {
    final days = <int>{};
    for (final entry in p.dailyDone) {
      final date = DateTime.tryParse(entry.split('|').first);
      if (date != null) days.add(dayNumber(date));
    }
    final last = p.lastPlayDate == null
        ? null
        : DateTime.tryParse(p.lastPlayDate!);
    if (last != null) {
      // La série enregistrée donne les derniers jours de jeu.
      for (var i = 0; i < p.streak; i++) {
        days.add(dayNumber(last) - i);
      }
    }
    final perDay = <String, Set<String>>{};
    for (final e in p.dailyDone) {
      final parts = e.split('|');
      if (parts.length == 2) (perDay[parts[0]] ??= {}).add(parts[1]);
    }
    final full = {
      for (final e in perDay.entries)
        if (e.value.length >= GameKind.ordered.length)
          dayNumber(DateTime.parse(e.key)),
    };
    var stats = Stats(
      games: {
        for (final e in p.games.entries)
          e.key: GameRecord(played: e.value.wins, wins: e.value.wins),
      },
      activeDays: days,
      fullDays: full,
    );
    stats = stats.withBadges(dateKey(today()));
    return stats;
  }

  final Map<GameKind, GameRecord> games;

  /// Jours (voir [dayNumber]) où au moins une grille a été terminée.
  final Set<int> activeDays;

  /// Succès obtenus : identifiant → date d'obtention.
  final Map<String, String> unlocked;

  /// Jours où tous les défis du jour ont été terminés.
  final Set<int> fullDays;

  /// Grilles gagnées par jour (voir [dayNumber]).
  final Map<int, int> dayWins;

  /// Grilles gagnées ce jour-là. Les jours d'avant l'arrivée de ce compteur
  /// sont seulement connus comme joués : ils comptent pour une grille.
  int winsOn(DateTime date) {
    final day = dayNumber(date);
    return dayWins[day] ?? (activeDays.contains(day) ? 1 : 0);
  }

  GameRecord game(GameKind kind) => games[kind] ?? const GameRecord();

  /// Les jeux, du plus joué au moins joué ; à égalité, l'ordre de l'accueil.
  List<GameKind> get byPlays {
    const home = GameKind.ordered;
    return [...home]..sort((a, b) {
      final plays = game(b).played.compareTo(game(a).played);
      return plays != 0 ? plays : home.indexOf(a).compareTo(home.indexOf(b));
    });
  }

  int get totalWins => games.values.fold(0, (a, g) => a + g.wins);
  int get totalPlayed => games.values.fold(0, (a, g) => a + g.played);
  int get totalPerfect => games.values.fold(0, (a, g) => a + g.perfect);
  int get totalSeconds => games.values.fold(0, (a, g) => a + g.seconds);

  bool hasBestAt(String difficulty) =>
      games.values.any((g) => g.best.containsKey(difficulty));

  StreakResult streakAt(DateTime date) =>
      softStreak(activeDays, dayNumber(date));

  int get bestStreak => softStreak(activeDays, dayNumber(today())).best;

  bool isUnlocked(String id) => unlocked.containsKey(id);

  /// Accorde les succès mérités ; [newly] reçoit leurs identifiants.
  Stats withBadges(String date, {List<String>? newly}) {
    final next = {...unlocked};
    for (final b in badges) {
      if (!next.containsKey(b.id) && b.test(this)) {
        next[b.id] = date;
        newly?.add(b.id);
      }
    }
    return next.length == unlocked.length ? this : copyWith(unlocked: next);
  }

  Stats copyWith({
    Map<GameKind, GameRecord>? games,
    Set<int>? activeDays,
    Map<String, String>? unlocked,
    Set<int>? fullDays,
    Map<int, int>? dayWins,
  }) => Stats(
    games: games ?? this.games,
    activeDays: activeDays ?? this.activeDays,
    unlocked: unlocked ?? this.unlocked,
    fullDays: fullDays ?? this.fullDays,
    dayWins: dayWins ?? this.dayWins,
  );

  Map<String, dynamic> toJson() => {
    'v': version,
    'games': {for (final e in games.entries) e.key.name: e.value.toJson()},
    'days': activeDays.toList()..sort(),
    'badges': unlocked,
    'fullDays': fullDays.toList()..sort(),
    'dayWins': {for (final e in dayWins.entries) '${e.key}': e.value},
  };
}

class StatsController extends Notifier<Stats> {
  static const key = 'stats.v1';

  @override
  Stats build() {
    final store = ref.read(prefsStoreProvider);
    final json = store.readJson(key);
    if (json != null) return Stats.fromJson(json);
    // Première ouverture depuis l'arrivée des statistiques : on reprend
    // l'historique de l'ancienne progression.
    final legacy = store.readJson(ProgressController.storageKey);
    final migrated = legacy == null
        ? const Stats()
        : Stats.migrate(Progress.fromJson(legacy));
    store.writeJson(key, migrated.toJson());
    return migrated;
  }

  void _save(Stats next) {
    state = next;
    ref.read(prefsStoreProvider).writeJson(key, next.toJson());
  }

  /// Efface statistiques et succès (réinitialisation de la progression).
  void reset() {
    state = const Stats();
    ref.read(prefsStoreProvider).remove(key);
  }

  /// Remplace tout (import d'une sauvegarde).
  void restore(Stats next) => _save(next);

  /// Enregistre une grille perdue.
  void recordLoss(GameKind kind, Duration time) {
    final g = state.game(kind);
    _save(
      state.copyWith(
        games: {
          ...state.games,
          kind: g.copyWith(
            played: g.played + 1,
            seconds: g.seconds + time.inSeconds,
          ),
        },
      ),
    );
  }

  /// Enregistre une victoire ; [progress] est l'état après la victoire.
  /// Renvoie les succès tout juste obtenus, et si un meilleur temps est battu.
  ({List<String> badges, bool record}) recordWin({
    required GameSession session,
    required Duration time,
    required bool perfect,
    required Progress progress,
  }) {
    final now = today();
    final kind = session.kind;
    final difficulty = session.difficulty;
    final g = state.game(kind);
    final seconds = time.inSeconds;
    final old = g.best[difficulty.name];
    final mode = GameRecord.modeKey(
      session.variant,
      session.twist,
      difficulty.name,
    );
    final oldMode = g.modeBest[mode];
    // La première grille d'un mode pose un temps, elle n'en bat pas un.
    final record = oldMode != null && seconds < oldMode;
    final dailyToday = GameKind.ordered
        .where((k) => progress.isDailyDone(k, now))
        .length;
    var next = state.copyWith(
      games: {
        ...state.games,
        kind: g.copyWith(
          played: g.played + 1,
          wins: g.wins + 1,
          perfect: g.perfect + (perfect ? 1 : 0),
          seconds: g.seconds + seconds,
          best: {
            ...g.best,
            difficulty.name: old == null || seconds < old ? seconds : old,
          },
          modeBest: {
            ...g.modeBest,
            mode: oldMode == null || record ? seconds : oldMode,
          },
        ),
      },
      activeDays: {...state.activeDays, dayNumber(now)},
      dayWins: {...state.dayWins, dayNumber(now): state.winsOn(now) + 1},
    );
    if (dailyToday >= GameKind.ordered.length) {
      next = next.copyWith(fullDays: {...next.fullDays, dayNumber(now)});
    }
    final newly = <String>[];
    next = next.withBadges(dateKey(now), newly: newly);
    _save(next);
    return (badges: newly, record: record);
  }
}

final statsProvider = NotifierProvider<StatsController, Stats>(
  StatsController.new,
);
