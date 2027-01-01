import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/engine/difficulty.dart';
import '../../core/engine/game_session.dart';
import '../../core/engine/saved_games.dart';
import '../../core/progress/game_kind.dart';
import '../../core/progress/progress.dart';
import '../../core/seed/fr_dates.dart';
import '../../core/storage/prefs_store.dart';
import '../../core/tutorial/tutorial_screen.dart';
import '../../core/widgets/game_art.dart';
import '../../core/widgets/pebble.dart';
import '../../core/widgets/variant_art.dart';
import '../../core/widgets/zen_ui.dart';
import 'game_routes.dart';

Future<void> showGameSheet(BuildContext context, GameKind kind) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => GameSheet(kind: kind),
    );

/// Fiche d'un jeu : progression, mode, difficulté.
class GameSheet extends ConsumerStatefulWidget {
  const GameSheet({super.key, required this.kind});

  final GameKind kind;

  @override
  ConsumerState<GameSheet> createState() => _GameSheetState();
}

class _GameSheetState extends ConsumerState<GameSheet> {
  late final String _key = 'sheet.${widget.kind.name}';
  late String _variant;
  late String _twist;
  late Difficulty _difficulty;

  @override
  void initState() {
    super.initState();
    // On retrouve le dernier choix fait pour ce jeu.
    final saved = ref.read(prefsStoreProvider).readJson(_key);
    _variant = widget.kind.variant(saved?['variant'] as String? ?? '').id;
    _twist = widget.kind.twists.isEmpty
        ? 'none'
        : widget.kind.twist(saved?['twist'] as String? ?? '').id;
    _difficulty = Difficulty.values.firstWhere(
      (d) => d.name == saved?['difficulty'],
      orElse: () => Difficulty.medium,
    );
  }

  void _play() {
    ref.read(prefsStoreProvider).writeJson(_key, {
      'variant': _variant,
      'twist': _twist,
      'difficulty': _difficulty.name,
    });
    final nav = Navigator.of(context)..pop();
    openGame(
      nav.context,
      GameSession.free(widget.kind, _difficulty, _variant, twist: _twist),
    );
  }

  void _resume(SavedGame game) {
    final nav = Navigator.of(context)..pop();
    openGame(nav.context, game.session);
  }

  @override
  Widget build(BuildContext context) {
    final kind = widget.kind;
    final saved = savedFreeGame(ref.watch(savedGamesProvider), kind);
    final stats = ref.watch(progressProvider).stats(kind);
    final level = stats.level.level;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final need = [
      kind.variant(_variant).unlockLevel,
      if (kind.twists.isNotEmpty) kind.twist(_twist).unlockLevel,
    ].reduce((a, b) => a > b ? a : b);
    final locked = need > level;
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 0, 22, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      GameArt(kind: kind, size: 76),
                      const SizedBox(width: 18),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            OneLine(
                              kind.title,
                              style: theme.textTheme.headlineMedium,
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: scheme.primaryContainer,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    'Niv. $level',
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      color: scheme.primary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Flexible(
                                  child: OneLine(
                                    '${stats.wins} '
                                    '${stats.wins > 1 ? 'résolues' : 'résolue'}',
                                    style: theme.textTheme.bodyLarge?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    kind.rules,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => showTutorial(context, kind),
                      icon: const Icon(Icons.help_outline_rounded),
                      label: const Text('Comment jouer ?'),
                    ),
                  ),
                  if (kind.hasVariants) ...[
                    const SizedBox(height: 20),
                    Text('Mode', style: theme.textTheme.headlineSmall),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 186,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        clipBehavior: Clip.none,
                        itemCount: kind.variants.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 14),
                        itemBuilder: (context, i) {
                          final v = kind.variants[i];
                          return _ModeCard(
                            kind: kind,
                            variant: v,
                            selected: v.id == _variant,
                            locked: v.unlockLevel > level,
                            onTap: () => setState(() => _variant = v.id),
                          );
                        },
                      ),
                    ),
                  ],
                  if (kind.twists.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Text('Règle', style: theme.textTheme.headlineSmall),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        for (final t in kind.twists) ...[
                          if (t != kind.twists.first) const SizedBox(width: 12),
                          Expanded(
                            child: _TwistCard(
                              twist: t,
                              selected: t.id == _twist,
                              locked: t.unlockLevel > level,
                              onTap: () => setState(() => _twist = t.id),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                  const SizedBox(height: 20),
                  Text('Difficulté', style: theme.textTheme.headlineSmall),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      for (final d in Difficulty.values) ...[
                        if (d.index > 0) const SizedBox(width: 10),
                        Expanded(
                          child: _DifficultyTile(
                            difficulty: d,
                            selected: d == _difficulty,
                            onTap: () => setState(() => _difficulty = d),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
          // Toujours visible, même quand la fiche défile.
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 12, 22, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PrimaryButton(
                  label: locked ? 'Débloqué au niv. $need' : 'Jouer',
                  icon: locked
                      ? Icons.lock_outline_rounded
                      : Icons.play_arrow_rounded,
                  onTap: locked ? null : _play,
                ),
                if (saved != null) ...[
                  const SizedBox(height: 10),
                  SecondaryButton(
                    label:
                        'Reprendre · ${saved.session.shortSubtitle} · '
                        '${clockTime(saved.elapsed.inSeconds)}',
                    onTap: () => _resume(saved),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TwistCard extends StatelessWidget {
  const _TwistCard({
    required this.twist,
    required this.selected,
    required this.locked,
    required this.onTap,
  });

  final GameVariant twist;
  final bool selected;
  final bool locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final icon = locked
        ? Icons.lock_outline_rounded
        : twist.id == 'belts'
        ? Icons.swap_horiz_rounded
        : Icons.grid_view_rounded;
    return ZenCard(
      onTap: onTap,
      radius: 22,
      padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
      color: selected ? scheme.primaryContainer : scheme.surfaceContainerHigh,
      borderColor: selected ? scheme.primary : scheme.outlineVariant,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            color: selected ? scheme.primary : scheme.onSurfaceVariant,
          ),
          const SizedBox(height: 10),
          Text(
            twist.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 2),
          Text(
            locked ? 'Niv. ${twist.unlockLevel}' : twist.description,
            maxLines: 2,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.kind,
    required this.variant,
    required this.selected,
    required this.locked,
    required this.onTap,
  });

  final GameKind kind;
  final GameVariant variant;
  final bool selected;
  final bool locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SizedBox(
      width: 170,
      child: ZenCard(
        onTap: onTap,
        radius: 24,
        padding: const EdgeInsets.all(10),
        color: selected ? scheme.primaryContainer : scheme.surfaceContainerHigh,
        borderColor: selected ? scheme.primary : scheme.outlineVariant,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Opacity(
                    opacity: locked ? 0.35 : 1,
                    child: VariantArt(kind: kind, variant: variant.id),
                  ),
                  if (selected)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: scheme.primary,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.check_rounded,
                          size: 18,
                          color: scheme.onPrimary,
                        ),
                      ),
                    ),
                  if (locked)
                    Center(
                      child: Icon(
                        Icons.lock_outline_rounded,
                        color: scheme.onSurfaceVariant,
                        size: 28,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                variant.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 2, 4, 4),
              child: Text(
                locked ? 'Niv. ${variant.unlockLevel}' : variant.description,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DifficultyTile extends StatelessWidget {
  const _DifficultyTile({
    required this.difficulty,
    required this.selected,
    required this.onTap,
  });

  final Difficulty difficulty;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return ZenCard(
      onTap: onTap,
      radius: 22,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
      color: selected ? scheme.primaryContainer : scheme.surfaceContainerHigh,
      borderColor: selected ? scheme.primary : scheme.outlineVariant,
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < 4; i++)
                Container(
                  width: 7,
                  height: 7,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < difficulty.dots
                        ? scheme.primary
                        : scheme.surfaceContainerHighest,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          FittedBox(
            child: Text(
              difficulty.label,
              style: theme.textTheme.titleMedium?.copyWith(
                color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '+${difficulty.reward}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 5),
                const Pebble(size: 15),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
