import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/prefs_store.dart';

/// Motifs en plus des couleurs : aide à distinguer les zones (daltonisme).
/// Réglage local, mémorisé sur l'appareil.
class KingsPatterns extends Notifier<bool> {
  static const _key = 'kings.patterns';

  @override
  bool build() => ref.read(prefsStoreProvider).readJson(_key)?['on'] == true;

  void toggle() {
    state = !state;
    ref.read(prefsStoreProvider).writeJson(_key, {'on': state});
  }
}

final kingsPatternsProvider = NotifierProvider<KingsPatterns, bool>(
  KingsPatterns.new,
);
