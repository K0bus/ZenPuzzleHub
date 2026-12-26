import 'dart:convert';

import 'progress.dart';
import 'stats.dart';

/// Sauvegarde locale des progrès : un simple fichier JSON, jamais envoyé.
const backupApp = 'zenpuzzlehub';
const backupFormat = 1;

class BackupException implements Exception {
  const BackupException(this.message);
  final String message;
  @override
  String toString() => message;
}

class BackupData {
  const BackupData(this.progress, this.stats);
  final Progress progress;
  final Stats stats;
}

String encodeBackup(Progress progress, Stats stats, DateTime at) =>
    const JsonEncoder.withIndent('  ').convert({
      'app': backupApp,
      'format': backupFormat,
      'exportedAt': at.toIso8601String(),
      'progress': progress.toJson(),
      'stats': stats.toJson(),
    });

/// Lit une sauvegarde ; lève [BackupException] si le fichier n'est pas valide.
BackupData decodeBackup(String text) {
  final Object? root;
  try {
    root = jsonDecode(text);
  } on FormatException {
    throw const BackupException("Ce fichier n'est pas un JSON valide.");
  }
  if (root is! Map<String, dynamic> || root['app'] != backupApp) {
    throw const BackupException(
      "Ce fichier n'est pas une sauvegarde Zen Puzzle Hub.",
    );
  }
  final format = root['format'];
  if (format is! int || format > backupFormat) {
    throw const BackupException(
      'Cette sauvegarde vient d\'une version plus récente de l\'app.',
    );
  }
  try {
    final progress = Progress.fromJson(
      root['progress'] as Map<String, dynamic>,
    );
    final statsJson = root['stats'] as Map<String, dynamic>?;
    return BackupData(
      progress,
      statsJson == null ? Stats.migrate(progress) : Stats.fromJson(statsJson),
    );
  } on TypeError {
    throw const BackupException('La sauvegarde est abîmée.');
  }
}
