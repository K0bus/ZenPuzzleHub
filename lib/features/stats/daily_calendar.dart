import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/engine/game_session.dart';
import '../../core/progress/game_kind.dart';
import '../../core/progress/progress.dart';
import '../../core/seed/daily_seed.dart';
import '../../core/seed/fr_dates.dart';
import '../../core/widgets/game_art.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/zen_ui.dart';
import '../hub/game_routes.dart';

/// Historique du défi du jour : un mois à la fois, une case par jour.
class DailyCalendar extends ConsumerStatefulWidget {
  const DailyCalendar({super.key});

  @override
  ConsumerState<DailyCalendar> createState() => _DailyCalendarState();
}

class _DailyCalendarState extends ConsumerState<DailyCalendar> {
  late DateTime _month = DateTime(today().year, today().month);
  DateTime? _selected;

  static const _maxMonthsBack = 36;

  bool get _isCurrent =>
      _month.year == today().year && _month.month == today().month;

  bool get _canGoBack {
    final t = today();
    return (t.year - _month.year) * 12 + t.month - _month.month <
        _maxMonthsBack;
  }

  void _go(int delta) => setState(() {
    _month = DateTime(_month.year, _month.month + delta);
    _selected = null;
  });

  @override
  Widget build(BuildContext context) {
    final progress = ref.watch(progressProvider);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final now = today();
    final total = GameKind.ordered.length;
    final days = DateUtils.getDaysInMonth(_month.year, _month.month);
    final offset = DateTime(_month.year, _month.month).weekday - 1;
    final selected = _selected;
    final doneThatDay = selected == null
        ? 0
        : GameKind.ordered
              .where((k) => progress.isDailyDone(k, selected))
              .length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Row(
          children: [
            SquareButton(
              icon: Icons.chevron_left_rounded,
              tooltip: 'Mois précédent',
              onTap: _canGoBack ? () => _go(-1) : null,
            ),
            Expanded(
              child: Text(
                frenchMonthYear(_month),
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge,
              ),
            ),
            SquareButton(
              icon: Icons.chevron_right_rounded,
              tooltip: 'Mois suivant',
              onTap: _isCurrent ? null : () => _go(1),
            ),
          ],
        ),
        const SizedBox(height: 16),
        ZenCard(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Row(
                children: [
                  for (final l in const ['L', 'M', 'M', 'J', 'V', 'S', 'D'])
                    Expanded(
                      child: Center(
                        child: Text(
                          l,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              for (var row = 0; row < (offset + days + 6) ~/ 7; row++)
                Row(
                  children: [
                    for (var col = 0; col < 7; col++)
                      Expanded(
                        child: _cell(
                          row * 7 + col - offset + 1,
                          days,
                          progress,
                          now,
                          total,
                          scheme,
                          theme,
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (selected != null)
          ZenCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(frenchDate(selected), style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                Text(
                  doneThatDay == total
                      ? 'Tous les défis sont terminés.'
                      : '$doneThatDay / $total terminés. Touche un jeu pour '
                            'faire son défi, sans limite de date.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final k in GameKind.ordered)
                      _DayGame(
                        kind: k,
                        done: progress.isDailyDone(k, selected),
                        onPlay: () =>
                            openGame(context, GameSession.daily(k, selected)),
                      ),
                  ],
                ),
              ],
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              'Plus la case est pleine, plus tu as terminé de défis ce '
              'jour-là. Touche un jour pour le détail.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }

  Widget _cell(
    int day,
    int days,
    Progress progress,
    DateTime now,
    int total,
    ColorScheme scheme,
    ThemeData theme,
  ) {
    if (day < 1 || day > days) return const SizedBox(height: 48);
    final date = DateTime(_month.year, _month.month, day);
    final future = date.isAfter(now);
    final count = future
        ? 0
        : GameKind.ordered.where((k) => progress.isDailyDone(k, date)).length;
    final isToday = date == now;
    final isSel = _selected == date;
    return Padding(
      padding: const EdgeInsets.all(3),
      child: Pressable(
        semanticLabel: future
            ? '$day'
            : '$day, $count défi${count > 1 ? 's' : ''} sur $total',
        onTap: future ? null : () => setState(() => _selected = date),
        child: AspectRatio(
          aspectRatio: 1,
          child: Container(
            decoration: BoxDecoration(
              color: count == 0
                  ? scheme.surfaceContainerHighest.withValues(alpha: 0.5)
                  : scheme.secondary.withValues(
                      alpha: 0.25 + 0.75 * count / total,
                    ),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isSel || isToday ? scheme.primary : Colors.transparent,
                width: 2,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              '$day',
              semanticsLabel: '',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: future
                    ? scheme.onSurfaceVariant.withValues(alpha: 0.4)
                    : count > total / 2
                    ? scheme.onSecondary
                    : scheme.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Le défi d'un jeu pour un jour donné : jouable, ou coché et en retrait s'il
/// est terminé.
class _DayGame extends StatelessWidget {
  const _DayGame({
    required this.kind,
    required this.done,
    required this.onPlay,
  });

  final GameKind kind;
  final bool done;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: kind.title,
      excludeFromSemantics: true,
      child: Pressable(
        semanticLabel: '${kind.title}, ${done ? 'terminé' : 'à faire'}',
        onTap: done ? null : onPlay,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Opacity(
              opacity: done ? 0.45 : 1,
              child: GameArt(kind: kind, size: 48),
            ),
            if (done)
              Positioned(
                right: -4,
                bottom: -4,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: scheme.secondary,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: scheme.surfaceContainer,
                      width: 2,
                    ),
                  ),
                  child: Icon(
                    Icons.check_rounded,
                    size: 14,
                    color: scheme.onSecondary,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
