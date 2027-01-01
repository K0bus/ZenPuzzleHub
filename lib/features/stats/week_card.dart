import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/progress/progress.dart';
import '../../core/progress/stats.dart';
import '../../core/seed/daily_seed.dart';
import '../../core/seed/fr_dates.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/zen_ui.dart';

/// Les grilles terminées, jour par jour, une semaine à la fois. Toucher une
/// barre donne le détail du jour.
class WeekCard extends ConsumerStatefulWidget {
  const WeekCard({super.key});

  @override
  ConsumerState<WeekCard> createState() => _WeekCardState();
}

class _WeekCardState extends ConsumerState<WeekCard> {
  static const _maxWeeksBack = 52;
  static const _plot = 96.0;
  static const _letters = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];

  int _back = 0;
  int? _selected;

  void _go(int delta) => setState(() {
    _back += delta;
    _selected = null;
  });

  String _grids(int n) => n == 0
      ? 'aucune grille'
      : n == 1
      ? '1 grille'
      : '$n grilles';

  @override
  Widget build(BuildContext context) {
    final stats = ref.watch(statsProvider);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final now = today();
    final monday = weekStart(
      DateTime(now.year, now.month, now.day - 7 * _back),
    );
    final days = [
      for (var i = 0; i < 7; i++)
        DateTime(monday.year, monday.month, monday.day + i),
    ];
    final wins = [for (final d in days) stats.winsOn(d)];
    final top = wins.reduce(math.max);
    final total = wins.reduce((a, b) => a + b);
    final selected = _selected;
    final title = switch (_back) {
      0 => 'Cette semaine',
      1 => 'Semaine dernière',
      _ => 'Semaine du ${monday.day}/${monday.month}',
    };
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    return ZenCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      child: Column(
        children: [
          Row(
            children: [
              SquareButton(
                icon: Icons.chevron_left_rounded,
                size: 44,
                tooltip: 'Semaine précédente',
                onTap: _back < _maxWeeksBack ? () => _go(1) : null,
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium,
                    ),
                    Text(
                      selected == null
                          ? _grids(total)
                          : '${frenchDate(days[selected])} · '
                                '${_grids(wins[selected])}',
                      textAlign: TextAlign.center,
                      style: muted,
                    ),
                  ],
                ),
              ),
              SquareButton(
                icon: Icons.chevron_right_rounded,
                size: 44,
                tooltip: 'Semaine suivante',
                onTap: _back > 0 ? () => _go(-1) : null,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Pressable(
                    semanticLabel: '${frenchDate(days[i])}, ${_grids(wins[i])}',
                    onTap: days[i].isAfter(now)
                        ? null
                        : () => setState(
                            () => _selected = selected == i ? null : i,
                          ),
                    child: ExcludeSemantics(
                      child: Column(
                        children: [
                          SizedBox(
                            height: _plot,
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: AnimatedContainer(
                                duration:
                                    MediaQuery.disableAnimationsOf(context)
                                    ? Duration.zero
                                    : const Duration(milliseconds: 260),
                                curve: Curves.easeOutCubic,
                                width: 20,
                                height: wins[i] == 0
                                    ? 3
                                    : 8 + (_plot - 8) * wins[i] / top,
                                decoration: BoxDecoration(
                                  color: wins[i] == 0
                                      ? scheme.surfaceContainerHighest
                                      : scheme.secondary.withValues(
                                          alpha:
                                              selected == null || selected == i
                                              ? 1
                                              : 0.4,
                                        ),
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(4),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _letters[i],
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: days[i] == now
                                  ? scheme.primary
                                  : scheme.onSurfaceVariant,
                              fontWeight: days[i] == now
                                  ? FontWeight.w700
                                  : null,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
