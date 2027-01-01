import '../../../core/widgets/effects_clock.dart';
import '../state/pipes_controller.dart';

/// Durée de la vague de lumière de victoire, à garder sous le `winDelay`.
const pipesWaveSeconds = 1.0;

/// Durée du quart de tour d'une tuile.
const pipesTurnSeconds = 0.18;

/// Dates des effets du plateau Tuyaux, sur l'horloge maîtresse [clock].
///
/// Le peintre relit ces dates à chaque image (via [EffectsClock.phase]) :
/// aucune valeur n'est figée à sa construction.
class PipesEffects {
  PipesEffects(this.clock, PipesController c)
    : checkpoints = c.puzzle.checkpoints.toSet(),
      turnAt = List.filled(c.size * c.size, null),
      turnBack = List.filled(c.size * c.size, false);

  final EffectsClock clock;

  /// Étapes obligatoires (calculées une seule fois).
  final Set<int> checkpoints;

  /// Date du dernier quart de tour de chaque tuile.
  final List<double?> turnAt;

  /// Vrai si ce quart de tour était une annulation (sens antihoraire).
  final List<bool> turnBack;

  /// Rang de chaque tuile du chemin gagnant (source = 0), une fois la vague
  /// lancée ; `null` avant.
  Map<int, int>? waveIndex;

  /// Début de la vague de victoire.
  double? wonAt;
}
