import '../progress/game_kind.dart';
import '../storage/prefs_store.dart';

/// Mémorise, localement, les tutoriels déjà présentés (ouverture automatique
/// à la toute première partie d'un jeu). Rien ne quitte l'appareil.
abstract final class TutorialPrefs {
  static String _key(GameKind kind) => 'tutorial.${kind.name}';

  static bool seen(PrefsStore store, GameKind kind) =>
      store.readJson(_key(kind))?['seen'] == true;

  static Future<void> markSeen(PrefsStore store, GameKind kind) =>
      store.writeJson(_key(kind), {'seen': true});
}
