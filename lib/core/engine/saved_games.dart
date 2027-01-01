import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../progress/game_kind.dart';
import '../storage/prefs_store.dart';
import 'game_session.dart';

/// Une partie laissée en cours.
class SavedGame {
  const SavedGame(this.session, this.savedAt);

  /// La session, prête à être rouverte ([GameSession.saved] est rempli).
  final GameSession session;

  /// Instant de la sauvegarde (ms depuis 1970), pour trier.
  final int savedAt;

  Duration get elapsed =>
      Duration(milliseconds: session.saved?['ms'] as int? ?? 0);
}

/// Parties en cours : une partie libre et un défi du jour au plus par jeu,
/// gardés uniquement sur l'appareil.
class SavedGamesController extends Notifier<Map<String, SavedGame>> {
  static String slot(GameKind kind, SessionType type) =>
      'save.${type.name}.${kind.name}';

  @override
  Map<String, SavedGame> build() {
    final store = ref.read(prefsStoreProvider);
    final games = <String, SavedGame>{};
    for (final kind in GameKind.values) {
      for (final type in SessionType.values) {
        final key = slot(kind, type);
        final game = _decode(store.readJson(key));
        if (game != null) games[key] = game;
      }
    }
    return games;
  }

  static SavedGame? _decode(Map<String, dynamic>? json) {
    if (json == null) return null;
    try {
      final session = GameSession.fromJson(
        json['session'] as Map<String, dynamic>,
        saved: json['game'] as Map<String, dynamic>,
      );
      return session == null ? null : SavedGame(session, json['at'] as int);
    } on TypeError {
      return null;
    }
  }

  /// Garde la partie [game] (voir `GameController.snapshot`) de [session].
  void save(GameSession session, Map<String, dynamic> game) {
    final key = slot(session.kind, session.type);
    final at = DateTime.now().millisecondsSinceEpoch;
    state = {...state, key: SavedGame(session.withSave(game), at)};
    ref.read(prefsStoreProvider).writeJson(key, {
      'session': session.toJson(),
      'game': game,
      'at': at,
    });
  }

  /// Oublie la sauvegarde de cette grille ; une autre grille du même jeu,
  /// laissée en cours, n'est pas touchée.
  void discard(GameSession session) {
    final key = slot(session.kind, session.type);
    final kept = state[key];
    if (kept == null || kept.session.seed != session.seed) return;
    state = {...state}..remove(key);
    ref.read(prefsStoreProvider).remove(key);
  }

  /// Oublie toutes les parties en cours.
  void clear() {
    for (final key in state.keys) {
      ref.read(prefsStoreProvider).remove(key);
    }
    state = const {};
  }
}

final savedGamesProvider =
    NotifierProvider<SavedGamesController, Map<String, SavedGame>>(
      SavedGamesController.new,
    );

/// Partie libre en cours d'un jeu.
SavedGame? savedFreeGame(Map<String, SavedGame> games, GameKind kind) =>
    games[SavedGamesController.slot(kind, SessionType.free)];

/// Défi en cours d'un jeu pour la grille du [date].
SavedGame? savedDailyGame(
  Map<String, SavedGame> games,
  GameKind kind,
  DateTime date,
) {
  final game = games[SavedGamesController.slot(kind, SessionType.daily)];
  return game?.session.date == date ? game : null;
}
