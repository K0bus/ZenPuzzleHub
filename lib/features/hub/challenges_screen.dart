import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/engine/game_session.dart';
import '../../core/engine/saved_games.dart';
import '../../core/progress/challenges.dart';
import '../../core/progress/progress.dart';
import '../../core/seed/daily_seed.dart';
import '../../core/widgets/game_art.dart';
import '../../core/widgets/pebble.dart';
import '../../core/widgets/reveal.dart';
import '../../core/widgets/zen_ui.dart';
import 'game_routes.dart';
import 'game_sheet.dart';

/// Défis du jour et de la semaine.
class ChallengesScreen extends ConsumerStatefulWidget {
  const ChallengesScreen({super.key});

  @override
  ConsumerState<ChallengesScreen> createState() => _ChallengesScreenState();
}

class _ChallengesScreenState extends ConsumerState<ChallengesScreen> {
  ChallengePeriod _period = ChallengePeriod.day;

  String _renewal(DateTime day) {
    if (_period == ChallengePeriod.day) return 'Renouvelés à minuit';
    final days = 8 - day.weekday;
    return days <= 1 ? 'Renouvelés à minuit' : 'Renouvelés dans $days jours';
  }

  void _open(Challenge c, DateTime day) {
    final kind = c.kind;
    if (kind == null) return;
    if (_period == ChallengePeriod.day) {
      if (!c.done) openGame(context, GameSession.daily(kind, day));
    } else {
      showGameSheet(context, kind);
    }
  }

  @override
  Widget build(BuildContext context) {
    final progress = ref.watch(progressProvider);
    final saves = ref.watch(savedGamesProvider);
    final theme = Theme.of(context);
    final day = today();
    final list = challengesFor(progress, _period, day);
    final done = list.where((c) => c.done).length;
    final muted = theme.textTheme.bodyLarge?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            ZenHeader(title: 'Défis', pebbles: progress.pebbles),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: ZenTabs(
                labels: const ["Aujourd'hui", 'Cette semaine'],
                index: _period.index,
                onChanged: (i) =>
                    setState(() => _period = ChallengePeriod.values[i]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 22, 22, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                spacing: 12,
                children: [
                  Flexible(
                    child: OneLine(
                      '$done / ${list.length} terminés',
                      style: muted,
                    ),
                  ),
                  Flexible(child: OneLine(_renewal(day), style: muted)),
                ],
              ),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: ListView.separated(
                  key: ValueKey(_period),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 14),
                  itemBuilder: (context, i) => Reveal(
                    delay: Duration(milliseconds: 30 * i),
                    child: _ChallengeCard(
                      challenge: list[i],
                      started:
                          _period == ChallengePeriod.day &&
                          list[i].kind != null &&
                          savedDailyGame(saves, list[i].kind!, day) != null,
                      onTap: list[i].kind == null
                          ? null
                          : () => _open(list[i], day),
                    ),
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

class _ChallengeCard extends StatelessWidget {
  const _ChallengeCard({
    required this.challenge,
    this.started = false,
    this.onTap,
  });

  final Challenge challenge;

  /// Une partie de ce défi est en cours.
  final bool started;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final c = challenge;
    final muted = theme.textTheme.bodyLarge?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    return ZenCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(14, 18, 16, 18),
      borderColor: c.done ? scheme.secondary.withValues(alpha: 0.5) : null,
      child: Row(
        children: [
          c.kind == null
              ? Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  alignment: Alignment.center,
                  child: c.icon == null
                      ? const Pebble(size: 32)
                      : Icon(c.icon, size: 32, color: scheme.primary),
                )
              : GameArt(kind: c.kind!, size: 64),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        c.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
                    if (c.done)
                      Icon(
                        Icons.check_circle_rounded,
                        color: scheme.secondary,
                        size: 24,
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        started ? 'En cours · à reprendre' : c.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: started
                              ? scheme.primary
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    RewardTag(c.reward),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ZenBar(
                        value: c.ratio,
                        color: c.done ? scheme.secondary : null,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Text(
                      '${c.current.clamp(0, c.target)} / ${c.target}',
                      style: muted,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
