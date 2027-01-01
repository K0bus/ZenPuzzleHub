import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/engine/difficulty.dart';
import '../../core/progress/game_kind.dart';
import '../../core/progress/progress.dart';
import '../../core/progress/stats.dart';
import '../../core/seed/daily_seed.dart';
import '../../core/seed/fr_dates.dart';
import '../../core/widgets/game_art.dart';
import '../../core/widgets/zen_ui.dart';
import 'backup_card.dart';
import 'badges_view.dart';
import 'daily_calendar.dart';
import 'week_card.dart';

/// Statistiques, calendrier du défi du jour et succès.
class StatsScreen extends ConsumerStatefulWidget {
  const StatsScreen({super.key});

  @override
  ConsumerState<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends ConsumerState<StatsScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final pebbles = ref.watch(progressProvider.select((p) => p.pebbles));
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            ZenHeader(title: 'Statistiques', pebbles: pebbles),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: ZenTabs(
                labels: const ['Jeux', 'Calendrier', 'Succès'],
                index: _tab,
                onChanged: (i) => setState(() => _tab = i),
              ),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: KeyedSubtree(
                  key: ValueKey(_tab),
                  child: switch (_tab) {
                    0 => const _GamesTab(),
                    1 => const DailyCalendar(),
                    _ => const BadgesView(),
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GamesTab extends ConsumerStatefulWidget {
  const _GamesTab();

  @override
  ConsumerState<_GamesTab> createState() => _GamesTabState();
}

class _GamesTabState extends ConsumerState<_GamesTab> {
  final _open = <GameKind>{};

  @override
  Widget build(BuildContext context) {
    final stats = ref.watch(statsProvider);
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final streak = stats.streakAt(today());
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Row(
          children: [
            Expanded(
              child: _Figure(
                value: '${streak.current}',
                label: streak.current > 1 ? 'jours de série' : 'jour de série',
                icon: Icons.local_fire_department_outlined,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _Figure(
                value: '${streak.best}',
                label: 'meilleure série',
                icon: Icons.emoji_nature_outlined,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _Figure(
                value: frenchDuration(stats.totalSeconds),
                label: 'de temps zen',
                icon: Icons.self_improvement_outlined,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _Figure(
                value: '${stats.totalWins} / ${stats.totalPlayed}',
                label: 'grilles gagnées',
                icon: Icons.check_circle_outline_rounded,
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 12, 8, 20),
          child: Text(
            'Un jour de grâce par semaine : manquer une journée ne casse '
            'pas ta série.',
            style: muted,
          ),
        ),
        const WeekCard(),
        const SizedBox(height: 20),
        for (final kind in stats.byPlays)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _GameRow(
              kind: kind,
              record: stats.game(kind),
              open: _open.contains(kind),
              onTap: () => setState(
                () =>
                    _open.contains(kind) ? _open.remove(kind) : _open.add(kind),
              ),
            ),
          ),
        const SizedBox(height: 12),
        const BackupCard(),
      ],
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.value, required this.label, required this.icon});

  final String value;
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ZenCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
      child: Row(
        children: [
          Icon(icon, color: theme.colorScheme.primary, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleLarge,
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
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

class _GameRow extends StatelessWidget {
  const _GameRow({
    required this.kind,
    required this.record,
    required this.open,
    required this.onTap,
  });

  final GameKind kind;
  final GameRecord record;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return ZenCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
      child: Column(
        children: [
          Row(
            children: [
              GameArt(kind: kind, size: 48),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(kind.title, style: theme.textTheme.titleMedium),
                    Text(
                      record.played == 0
                          ? 'Aucune partie terminée'
                          : '${record.wins} '
                                '${record.wins > 1 ? 'gagnées' : 'gagnée'} · '
                                '${record.played} '
                                '${record.played > 1 ? 'jouées' : 'jouée'}',
                      style: muted,
                    ),
                  ],
                ),
              ),
              Icon(
                open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
          if (open) ...[
            const SizedBox(height: 14),
            for (final d in Difficulty.values)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(child: Text(d.label, style: muted)),
                    Text(
                      record.best[d.name] == null
                          ? '—'
                          : clockTime(record.best[d.name]!),
                      style: theme.textTheme.titleSmall,
                    ),
                  ],
                ),
              ),
            if (record.modeBest.isNotEmpty &&
                (kind.hasVariants || kind.twists.isNotEmpty)) ...[
              const Divider(height: 24),
              _ModeTimes(kind: kind, best: record.modeBest),
            ],
            const Divider(height: 24),
            for (final (label, value) in [
              ('Sans faute', '${record.perfect}'),
              if (record.average != null)
                ('Durée moyenne', clockTime(record.average!)),
              ('Temps passé', frenchDuration(record.seconds)),
            ])
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(child: Text(label, style: muted)),
                    Text(value, style: theme.textTheme.titleSmall),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// Meilleurs temps par mode : « Mini · Calme  1:12 ».
class _ModeTimes extends StatelessWidget {
  const _ModeTimes({required this.kind, required this.best});

  final GameKind kind;
  final Map<String, int> best;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final twists = kind.twists.isEmpty
        ? const ['none']
        : [for (final t in kind.twists) t.id];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Par mode', style: theme.textTheme.titleSmall),
        const SizedBox(height: 4),
        for (final v in kind.variants)
          for (final t in twists)
            for (final d in Difficulty.values)
              if (best[GameRecord.modeKey(v.id, t, d.name)] case final time?)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          [
                            if (kind.hasVariants) v.label,
                            if (t != 'none') kind.twist(t).label,
                            d.label,
                          ].join(' · '),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      Text(clockTime(time), style: theme.textTheme.titleSmall),
                    ],
                  ),
                ),
      ],
    );
  }
}
