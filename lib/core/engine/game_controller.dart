import 'package:material_ui/material_ui.dart';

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
  GameStatus status = GameStatus.playing;
  Hint? hint;
  String? message;
  final Stopwatch _clock = Stopwatch();

  Duration get elapsed => _clock.elapsed;
  bool get isOver => status != GameStatus.playing;
  bool get perfect => mistakes == 0;

  /// Calcule un indice pour l'état courant.
  Hint computeHint();

  void showHint() {
    if (isOver) return;
    hint = computeHint();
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
