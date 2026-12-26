import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/feedback/feedback_service.dart';
import '../../core/progress/backup.dart';
import '../../core/progress/progress.dart';
import '../../core/progress/stats.dart';
import '../../core/widgets/zen_ui.dart';

/// Sauvegarde manuelle : export et import d'un fichier JSON, sans réseau.
class BackupCard extends ConsumerWidget {
  const BackupCard({super.key});

  void _say(BuildContext context, String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _export(BuildContext context, WidgetRef ref) async {
    final text = encodeBackup(
      ref.read(progressProvider),
      ref.read(statsProvider),
      DateTime.now(),
    );
    try {
      final saved = await FilePicker.saveFile(
        fileName: 'zen-puzzle-hub-sauvegarde.json',
        bytes: Uint8List.fromList(utf8.encode(text)),
        mimeType: 'application/json',
        dialogTitle: 'Enregistrer ma sauvegarde',
      );
      if (!context.mounted) return;
      if (saved != null) {
        Haptics.success();
        _say(context, 'Sauvegarde enregistrée.');
      }
    } on Object {
      if (context.mounted) {
        Haptics.error();
        _say(context, "Impossible d'enregistrer le fichier.");
      }
    }
  }

  Future<void> _import(BuildContext context, WidgetRef ref) async {
    final BackupData data;
    try {
      final picked = await FilePicker.pickFiles(
        type: FileType.any,
        dialogTitle: 'Choisir une sauvegarde',
      );
      if (picked.isEmpty) return;
      final bytes = await picked.first.readAsBytes();
      data = decodeBackup(utf8.decode(bytes));
    } on BackupException catch (e) {
      if (context.mounted) {
        Haptics.error();
        _say(context, e.message);
      }
      return;
    } on Object {
      if (context.mounted) {
        Haptics.error();
        _say(context, 'Impossible de lire ce fichier.');
      }
      return;
    }
    if (!context.mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remplacer mes progrès ?'),
        content: const Text(
          'Les progrès de cet appareil seront remplacés par ceux de la '
          'sauvegarde. Tu peux d\'abord exporter l\'état actuel.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remplacer'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    ref.read(progressProvider.notifier).restore(data.progress);
    ref.read(statsProvider.notifier).restore(data.stats);
    Haptics.success();
    _say(context, 'Progrès restaurés.');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return ZenCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Sauvegarde', style: theme.textTheme.titleLarge),
          const SizedBox(height: 6),
          Text(
            'Un fichier JSON gardé où tu veux. Rien ne passe par internet.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: ToolButton(
                  icon: Icons.upload_file_outlined,
                  label: 'Exporter',
                  onTap: () => _export(context, ref),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ToolButton(
                  icon: Icons.download_outlined,
                  label: 'Importer',
                  onTap: () => _import(context, ref),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
