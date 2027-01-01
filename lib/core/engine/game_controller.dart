import 'package:material_ui/material_ui.dart';

import '../seed/prng.dart';

enum GameStatus { playing, won, lost }

/// Un indice : un message et les cases à mettre en évidence.
class Hint {
  const Hint(this.message, [this.cells = const []]);

  final String message;
  final List<int> cells;
}

/// Base commune des contrôleurs de jeu : vies, chrono, indice, fin de partie.
abstract class GameController extends ChangeNotifier {
  GameController({this.maxLives = 3}) : lives = maxLives {
    _clock.start();
  }

  /// Nombre de vies ; `null` pour un jeu sans vies.
  final int? maxLives;
  int? lives;
  int mistakes = 0;

  /// Indices demandés pendant la partie.
  int hintsUsed = 0;
  GameStatus status = GameStatus.playing;
  Hint? hint;
  String? message;
  final Stopwatch _clock = Stopwatch();

  /// Temps déjà joué avant une reprise.
  Duration _before = Duration.zero;

  /// Vrai quand la partie vient d'une sauvegarde.
  bool resumed = false;

  Duration get elapsed => _before + _clock.elapsed;
  bool get isOver => status != GameStatus.playing;
  bool get perfect => mistakes == 0;

  /// Suspend le chrono (application en arrière-plan, tutoriel ouvert).
  void pauseClock() => _clock.stop();

  /// Relance le chrono, sauf si la partie est finie.
  void resumeClock() {
    if (!isOver) _clock.start();
  }

  /// Empreinte de la grille de départ (voir [gridHash]) : une sauvegarde
  /// n'est reprise que si le générateur redonne exactement la même grille.
  int get fingerprint => 0;

  /// État du joueur en JSON (sans la grille, régénérée depuis la graine).
  @protected
  Map<String, dynamic> saveState() => const {};

  /// Remet l'état écrit par [saveState]. Doit tout lire et vérifier AVANT de
  /// modifier quoi que ce soit, et lever une exception si une donnée est
  /// invalide : la partie repart alors de zéro. Sans haptique ni
  /// `notifyListeners`, car appelé pendant la construction de l'écran.
  @protected
  void restoreState(Map<String, dynamic> json) =>
      throw UnsupportedError('reprise');

  /// Sauvegarde complète de la partie en cours.
  Map<String, dynamic> snapshot() => {
    'print': fingerprint,
    'ms': elapsed.inMilliseconds,
    'mistakes': mistakes,
    'hints': hintsUsed,
    if (lives != null) 'lives': lives,
    'state': saveState(),
  };

  /// Reprend une partie sauvegardée par [snapshot]. À appeler juste après la
  /// création du contrôleur. Renvoie faux (et ne change rien) si la sauvegarde
  /// manque, est abîmée ou concerne une autre grille.
  bool resume(Map<String, dynamic>? saved) {
    if (saved == null) return false;
    try {
      if (saved['print'] != fingerprint) return false;
      final ms = saved['ms'] as int;
      final errors = saved['mistakes'] as int;
      final hints = saved['hints'] as int? ?? 0;
      final left = saved['lives'] as int?;
      if (maxLives == null
          ? left != null
          : left == null || left < 1 || left > maxLives!) {
        return false;
      }
      restoreState(saved['state'] as Map<String, dynamic>);
      _before = Duration(milliseconds: ms);
      mistakes = errors;
      hintsUsed = hints;
      lives = left;
      return resumed = true;
    } catch (_) {
      return false;
    }
  }

  /// Calcule un indice pour l'état courant.
  Hint computeHint();

  void showHint() {
    if (isOver) return;
    hint = computeHint();
    hintsUsed++;
    message = null;
    notifyListeners();
  }

  void clearHint() {
    if (hint == null) return;
    hint = null;
    notifyListeners();
  }

  @protected
  void say(String text) {
    message = text;
    hint = null;
  }

  /// Enregistre une erreur ; termine la partie quand les vies sont épuisées.
  @protected
  void loseLife([String? why]) {
    mistakes++;
    if (why != null) say(why);
    if (lives != null) {
      lives = lives! - 1;
      if (lives! <= 0) {
        lives = 0;
        lose();
      }
    }
  }

  @protected
  void lose() {
    status = GameStatus.lost;
    hint = null;
    _clock.stop();
  }

  @protected
  void win() {
    status = GameStatus.won;
    hint = null;
    message = null;
    _clock.stop();
  }

  @override
  void dispose() {
    _clock.stop();
    super.dispose();
  }
}

/// Empreinte d'une suite d'entiers, stable d'un lancement à l'autre.
int gridHash(Iterable<int> values) {
  var h = 17;
  for (final v in values) {
    h = mixSeed(h * 31 + v);
  }
  return h;
}
