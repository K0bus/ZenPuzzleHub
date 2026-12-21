import 'package:material_ui/material_ui.dart';

import '../engine/game_controller.dart';
import '../engine/game_session.dart';
import '../progress/progress.dart';
import 'pebble.dart';
import 'reveal.dart';
import 'zen_ui.dart';

String formatDuration(Duration d) {
  final m = d.inMinutes;
  final s = (d.inSeconds % 60).toString().padLeft(2, '0');
  return '$m:$s';
}

/// Carte de fin de partie (victoire ou vies épuisées).
class GameOverlay extends StatelessWidget {
  const GameOverlay({
    super.key,
    required this.session,
    required this.controller,
    required this.reward,
    required this.onNext,
    required this.onRetry,
    required this.onHome,
  });

  final GameSession session;
  final GameController controller;
  final WinReward reward;
  final VoidCallback onNext;
  final VoidCallback onRetry;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final won = controller.status == GameStatus.won;
    final kind = session.kind;
    final muted = theme.textTheme.bodyLarge?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    return ColoredBox(
      color: scheme.surface.withValues(alpha: 0.88),
      child: Center(
        child: Reveal(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ZenCard(
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const PebbleStack(size: 72),
                  const SizedBox(height: 20),
                  Text(
                    won ? 'Bien joué' : 'Une pause',
                    style: theme.textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    won
                        ? (controller.perfect
                              ? 'Sans la moindre erreur. Respire.'
                              : kind.winMessage)
                        : kind.loseMessage,
                    textAlign: TextAlign.center,
                    style: muted,
                  ),
                  if (won) ...[
                    const SizedBox(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _Stat(
                          value: Text(
                            formatDuration(controller.elapsed),
                            style: theme.textTheme.titleLarge,
                          ),
                          label: 'Temps',
                        ),
                        _Stat(
                          value: RewardTag(reward.pebbles + reward.bonus),
                          label: reward.bonus > 0
                              ? 'dont ${reward.bonus} de défis'
                              : 'Galets',
                        ),
                        _Stat(
                          value: Text(
                            '+${reward.xp}',
                            style: theme.textTheme.titleLarge,
                          ),
                          label: 'XP',
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 28),
                  if (won && session.type == SessionType.free)
                    PrimaryButton(
                      label: 'Nouvelle grille',
                      icon: Icons.play_arrow_rounded,
                      onTap: onNext,
                    ),
                  if (!won)
                    PrimaryButton(
                      label: 'Recommencer',
                      icon: Icons.refresh_rounded,
                      onTap: onRetry,
                    ),
                  const SizedBox(height: 10),
                  SecondaryButton(label: 'Accueil', onTap: onHome),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});

  final Widget value;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      value,
      const SizedBox(height: 4),
      Text(label, style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}
