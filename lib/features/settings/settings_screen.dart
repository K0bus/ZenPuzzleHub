import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_info.dart';
import '../../core/feedback/feedback_service.dart';
import '../../core/progress/progress.dart';
import '../../core/settings/app_settings.dart';
import '../../core/widgets/zen_ui.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final c = ref.read(settingsProvider.notifier);
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            Row(
              children: [
                SquareButton(
                  icon: Icons.arrow_back_rounded,
                  size: 48,
                  tooltip: 'Retour',
                  onTap: () => Navigator.of(context).maybePop(),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: OneLine(
                    'Réglages',
                    style: theme.textTheme.headlineSmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            _Section(
              title: 'Retour haptique',
              children: [
                SwitchListTile(
                  title: const Text('Vibrations'),
                  value: s.hapticsOn,
                  onChanged: (v) {
                    c.setHaptics(v);
                    Haptics.tap();
                  },
                ),
                if (s.hapticsOn)
                  _Choice<HapticStrength>(
                    label: 'Intensité',
                    value: s.hapticStrength,
                    options: {
                      for (final h in HapticStrength.values) h: h.label,
                    },
                    onChanged: (h) {
                      c.setHapticStrength(h);
                      Haptics.success();
                    },
                  ),
              ],
            ),
            _Section(
              title: 'Affichage',
              children: [
                _Choice<ThemeMode>(
                  label: 'Thème',
                  value: s.themeMode,
                  options: const {
                    ThemeMode.system: 'Système',
                    ThemeMode.light: 'Clair',
                    ThemeMode.dark: 'Sombre',
                  },
                  onChanged: c.setThemeMode,
                ),
                SwitchListTile(
                  title: const Text('Réduire les animations'),
                  subtitle: Text(
                    'Appliqué à tous les jeux, en plus du réglage du système',
                    style: muted,
                  ),
                  value: s.reduceMotion,
                  onChanged: c.setReduceMotion,
                ),
              ],
            ),
            _Section(
              title: 'Accessibilité',
              children: [
                _Choice<TextSizeOption>(
                  label: 'Taille du texte',
                  value: s.textSize,
                  options: {for (final t in TextSizeOption.values) t: t.label},
                  onChanged: c.setTextSize,
                ),
                SwitchListTile(
                  title: const Text('Formes en plus des couleurs'),
                  subtitle: Text(
                    'Aide les daltoniens dans Inondation et Tri de tubes',
                    style: muted,
                  ),
                  value: s.shapes,
                  onChanged: c.setShapes,
                ),
              ],
            ),
            _Section(
              title: 'À propos',
              children: [
                ListTile(
                  title: const Text('Version'),
                  trailing: Text(appVersion),
                ),
                ListTile(
                  title: const Text('Licence'),
                  trailing: Text(licenseName),
                ),
                ListTile(
                  title: const Text('Code source'),
                  subtitle: Text(repoUrl, style: muted),
                  trailing: const Icon(Icons.copy_rounded, size: 20),
                  onTap: () {
                    Clipboard.setData(const ClipboardData(text: repoUrl));
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(const SnackBar(content: Text('Lien copié')));
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.lock_outline_rounded),
                  title: const Text('Aucune donnée collectée'),
                  subtitle: Text(
                    'Pas de publicité, pas de pistage : tout reste sur ton appareil.',
                    style: muted,
                  ),
                ),
                ListTile(
                  title: const Text('Licences des composants'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => showLicensePage(
                    context: context,
                    applicationName: 'Zen Puzzle Hub',
                    applicationVersion: appVersion,
                  ),
                ),
              ],
            ),
            _Section(
              title: 'Données',
              children: [
                ListTile(
                  title: Text(
                    'Réinitialiser la progression',
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                  subtitle: Text(
                    'Galets, niveaux, séries et défis',
                    style: muted,
                  ),
                  onTap: () => _confirmReset(context, ref),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmReset(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Tout effacer ?'),
        content: const Text(
          'Ta progression sera définitivement supprimée. '
          'Tes réglages sont conservés.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Réinitialiser'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    ref.read(progressProvider.notifier).reset();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Progression réinitialisée')),
      );
    }
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            child: Text(
              title,
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
          ),
          ZenCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Choix exclusif présenté en pastilles.
class _Choice<T> extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodyLarge),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final e in options.entries)
              ChoiceChip(
                label: Text(e.value),
                selected: e.key == value,
                onSelected: (_) => onChanged(e.key),
              ),
          ],
        ),
      ],
    ),
  );
}
