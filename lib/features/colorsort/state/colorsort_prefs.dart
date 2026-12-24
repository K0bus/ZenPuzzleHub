import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/prefs_store.dart';

/// Formes en plus des couleurs : aide à distinguer les liquides (daltonisme).
/// Réglage local, mémorisé sur l'appareil.
class ColorSortShapes extends Notifier<bool> {
  static const _key = 'colorsort.shapes';

  @override
  bool build() => ref.read(prefsStoreProvider).readJson(_key)?['on'] == true;

  void toggle() {
    state = !state;
    ref.read(prefsStoreProvider).writeJson(_key, {'on': state});
  }
}

final colorSortShapesProvider = NotifierProvider<ColorSortShapes, bool>(
  ColorSortShapes.new,
);
