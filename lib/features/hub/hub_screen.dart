import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/engine/game_session.dart';
import '../../core/engine/saved_games.dart';
import '../../core/progress/challenges.dart';
import '../../core/progress/game_kind.dart';
import '../../core/progress/progress.dart';
import '../../core/progress/stats.dart';
import '../../core/seed/daily_seed.dart';
import '../../core/seed/fr_dates.dart';
import '../../core/widgets/game_art.dart';
import '../../core/widgets/pebble.dart';
import '../../core/widgets/reveal.dart';
import '../../core/widgets/zen_ui.dart';
import '../stats/stats_screen.dart';
import 'challenges_screen.dart';
import '../settings/settings_screen.dart';
import 'game_routes.dart';
import 'game_sheet.dart';

class HubScreen extends ConsumerWidget {
  const HubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(progressProvider);
    final streak = ref.watch(statsProvider).streakAt(today()).current;
    final resumable = _latestSave(ref.watch(savedGamesProvider));
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final width = MediaQuery.sizeOf(context).width;
    final day = today();
    final daily = challengesFor(progress, ChallengePeriod.day, day);
    final dailyDone = daily.where((c) => c.done).length;
    final level = progress.level;
    final muted = theme.textTheme.bodyLarge?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    var delay = 0;
    Widget reveal(Widget child) => Reveal(
      delay: Duration(milliseconds: 40 * delay++),
      child: child,
    );

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
              sliver: SliverList.list(
                children: [
                  reveal(
                    Row(
                      children: [
                        // Sur un écran étroit, la place va d'abord au titre.
                        if (width >= 340) ...[
                          PebbleStack(size: width < 400 ? 40 : 52),
                          SizedBox(width: width < 400 ? 10 : 14),
                        ],
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              OneLine(
                                'Zen Puzzle Hub',
                                style: theme.textTheme.headlineSmall,
                              ),
                              OneLine(frenchDate(day), style: muted),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        PebblePill(count: progress.pebbles),
                        const SizedBox(width: 8),
                        SquareButton(
                          icon: Icons.settings_outlined,
                          size: 48,
                          tooltip: 'Réglages',
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const SettingsScreen(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),
                  if (resumable != null) ...[
                    reveal(_ResumeCard(game: resumable)),
                    const SizedBox(height: 16),
                  ],
                  reveal(
                    ZenCard(
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                      child: Row(
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: scheme.primary,
                                width: 2.5,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              '${level.level}',
                              style: theme.textTheme.headlineSmall?.copyWith(
                                color: scheme.primary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 20),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // À la ligne plutôt que de couper « Niveau » en deux
                                // sur les écrans étroits.
                                Wrap(
                                  spacing: 12,
                                  crossAxisAlignment: WrapCrossAlignment.end,
                                  children: [
                                    Text(
                                      'Niveau ${level.level}',
                                      style: theme.textTheme.headlineMedium,
                                    ),
                                    Text(
                                      '${level.current} / ${level.needed} XP',
                                      style: muted,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                ZenBar(value: level.ratio),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  reveal(
                    Row(
                      children: [
                        Expanded(
                          child: _StatCard(
                            icon: Icons.local_fire_department_outlined,
                            value: '$streak',
                            label: streak > 1
                                ? 'jours de série'
                                : 'jour de série',
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _StatCard(
                            icon: Icons.lightbulb_outline_rounded,
                            value: '${progress.freeHintsLeft}',
                            label: progress.freeHintsLeft > 1
                                ? 'indices offerts'
                                : 'indice offert',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  reveal(
                    ZenCard(
                      padding: const EdgeInsets.fromLTRB(20, 20, 16, 20),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const ChallengesScreen(),
                        ),
                      ),
                      child: Row(
                        children: [
                          const _IconTile(icon: Icons.auto_awesome_outlined),
                          const SizedBox(width: 20),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Défis',
                                  style: theme.textTheme.titleLarge,
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    Flexible(
                                      flex: 2,
                                      child: OneLine(
                                        "Aujourd'hui $dailyDone / "
                                        '${daily.length}',
                                        style: muted,
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: ZenBar(
                                        value: dailyDone / daily.length,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: scheme.onSurfaceVariant,
                            size: 30,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  reveal(
                    ZenCard(
                      padding: const EdgeInsets.fromLTRB(20, 20, 16, 20),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const StatsScreen(),
                        ),
                      ),
                      child: Row(
                        children: [
                          const _IconTile(icon: Icons.insights_outlined),
                          const SizedBox(width: 20),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Statistiques',
                                  style: theme.textTheme.titleLarge,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Calendrier, succès, sauvegarde',
                                  style: muted,
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: scheme.onSurfaceVariant,
                            size: 30,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 36),
                  reveal(Text('Jeux', style: theme.textTheme.headlineSmall)),
                  const SizedBox(height: 18),
                ],
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              sliver: SliverGrid.builder(
                gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 240,
                  mainAxisSpacing: 16,
                  crossAxisSpacing: 16,
                  // Assez haute pour son contenu, même étroite ou avec un
                  // texte agrandi.
                  mainAxisExtent: math.max(
                    (width - 40 + 16) / ((width - 40) / 256).ceil() / 1.25 -
                        16 / 1.25,
                    _GameCard.minHeight(context),
                  ),
                ),
                itemCount: GameKind.ordered.length,
                itemBuilder: (context, i) {
                  final kind = GameKind.ordered[i];
                  return Reveal(
                    delay: Duration(milliseconds: 200 + 40 * i),
                    child: _GameCard(
                      kind: kind,
                      level: progress.stats(kind).level,
                    ),
                  );
                },
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 28),
                child: Center(
                  child: Text(
                    'Sans pub · sans compte · rien ne quitte '
                    'ton téléphone',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// La partie en cours la plus récente. Un défi d'un jour passé n'est pas mis
/// en avant : il reste accessible depuis le calendrier.
SavedGame? _latestSave(Map<String, SavedGame> games) {
  SavedGame? latest;
  for (final g in games.values) {
    final daily = g.session.type == SessionType.daily;
    if (daily && g.session.date != today()) continue;
    if (latest == null || g.savedAt > latest.savedAt) latest = g;
  }
  return latest;
}

/// Raccourci vers la dernière partie laissée en cours.
class _ResumeCard extends StatelessWidget {
  const _ResumeCard({required this.game});

  final SavedGame game;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final session = game.session;
    return ZenCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      borderColor: scheme.primary.withValues(alpha: 0.5),
      onTap: () => openGame(context, session),
      child: Row(
        children: [
          GameArt(kind: session.kind, size: 56),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                OneLine(
                  'Reprendre ${session.kind.title}',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  '${session.subtitle} · '
                  '${clockTime(game.elapsed.inSeconds)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Icon(Icons.play_arrow_rounded, color: scheme.primary, size: 30),
        ],
      ),
    );
  }
}

class _IconTile extends StatelessWidget {
  const _IconTile({required this.icon, this.size = 56});

  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Icon(icon, color: scheme.primary, size: size / 2),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ZenCard(
      padding: const EdgeInsets.fromLTRB(14, 16, 10, 16),
      child: Row(
        children: [
          _IconTile(icon: icon, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value, style: theme.textTheme.headlineSmall),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GameCard extends StatelessWidget {
  const _GameCard({required this.kind, required this.level});

  final GameKind kind;
  final LevelInfo level;

  /// Vignette, titre, barre et marges.
  static double minHeight(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scaler = MediaQuery.textScalerOf(context);
    double line(TextStyle s) => scaler.scale(s.fontSize!) * (s.height ?? 1.3);
    // Un très grand « Niv. » dépasse sous la vignette.
    final extra = math.max(0.0, 14 + line(text.titleSmall!) - 56);
    return 118 + extra + line(text.titleLarge!);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ZenCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      onTap: () => showGameSheet(context, kind),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GameArt(kind: kind, size: 56),
              const SizedBox(width: 6),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.only(top: 14),
                  alignment: Alignment.topRight,
                  child: OneLine(
                    'Niv. ${level.level}',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const Spacer(),
          OneLine(kind.title, style: theme.textTheme.titleLarge),
          const SizedBox(height: 12),
          ZenBar(value: level.ratio),
        ],
      ),
    );
  }
}
