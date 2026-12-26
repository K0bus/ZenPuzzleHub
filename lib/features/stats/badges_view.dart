import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/progress/badges.dart' as b;
import '../../core/progress/stats.dart';
import '../../core/widgets/reveal.dart';
import '../../core/widgets/zen_ui.dart';

/// Les succès : discrets, sans compteur ni pression.
class BadgesView extends ConsumerWidget {
  const BadgesView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(statsProvider);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      itemCount: b.badges.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, i) {
        final badge = b.badges[i];
        final got = stats.isUnlocked(badge.id);
        return Reveal(
          delay: Duration(milliseconds: 30 * i),
          child: ZenCard(
            borderColor: got ? scheme.secondary.withValues(alpha: 0.5) : null,
            padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: got
                        ? scheme.secondaryContainer
                        : scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Icon(
                    badge.icon,
                    color: got
                        ? scheme.secondary
                        : scheme.onSurfaceVariant.withValues(alpha: 0.5),
                    size: 28,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        badge.title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: got ? null : scheme.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        got
                            ? 'Obtenu le ${_day(stats.unlocked[badge.id]!)}'
                            : badge.description,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// « 2026-12-26 » → « 26/12/2026 ».
  static String _day(String key) {
    final p = key.split('-');
    return p.length == 3 ? '${p[2]}/${p[1]}/${p[0]}' : key;
  }
}
