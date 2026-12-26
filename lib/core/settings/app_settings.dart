import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../feedback/feedback_service.dart';
import '../storage/prefs_store.dart';

/// Taille du texte, appliquée par-dessus le réglage système.
enum TextSizeOption {
  small('Petit', 0.9),
  normal('Normal', 1.0),
  large('Grand', 1.15),
  huge('Très grand', 1.3);

  const TextSizeOption(this.label, this.factor);
  final String label;
  final double factor;

  static TextSizeOption byName(Object? name) => values.firstWhere(
    (o) => o.name == name,
    orElse: () => TextSizeOption.normal,
  );
}

/// Réglages de l'application : 100 % locaux, jamais transmis.
class AppSettings {
  const AppSettings({
    this.hapticsOn = true,
    this.hapticStrength = HapticStrength.normal,
    this.reduceMotion = false,
    this.themeMode = ThemeMode.system,
    this.textSize = TextSizeOption.normal,
    this.shapes = false,
  });

  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
    hapticsOn: json['haptics'] as bool? ?? true,
    hapticStrength: HapticStrength.values.firstWhere(
      (s) => s.name == json['hapticStrength'],
      orElse: () => HapticStrength.normal,
    ),
    reduceMotion: json['reduceMotion'] as bool? ?? false,
    themeMode: ThemeMode.values.firstWhere(
      (m) => m.name == json['theme'],
      orElse: () => ThemeMode.system,
    ),
    textSize: TextSizeOption.byName(json['textSize']),
    shapes: json['shapes'] as bool? ?? false,
  );

  /// Retour haptique activé.
  final bool hapticsOn;
  final HapticStrength hapticStrength;

  /// « Réduire les animations », en plus du réglage système.
  final bool reduceMotion;
  final ThemeMode themeMode;
  final TextSizeOption textSize;

  /// Formes en plus des couleurs, pour tous les jeux concernés.
  final bool shapes;

  AppSettings copyWith({
    bool? hapticsOn,
    HapticStrength? hapticStrength,
    bool? reduceMotion,
    ThemeMode? themeMode,
    TextSizeOption? textSize,
    bool? shapes,
  }) => AppSettings(
    hapticsOn: hapticsOn ?? this.hapticsOn,
    hapticStrength: hapticStrength ?? this.hapticStrength,
    reduceMotion: reduceMotion ?? this.reduceMotion,
    themeMode: themeMode ?? this.themeMode,
    textSize: textSize ?? this.textSize,
    shapes: shapes ?? this.shapes,
  );

  Map<String, dynamic> toJson() => {
    'haptics': hapticsOn,
    'hapticStrength': hapticStrength.name,
    'reduceMotion': reduceMotion,
    'theme': themeMode.name,
    'textSize': textSize.name,
    'shapes': shapes,
  };
}

class SettingsController extends Notifier<AppSettings> {
  static const key = 'settings.v1';

  @override
  AppSettings build() {
    final json = ref.read(prefsStoreProvider).readJson(key);
    final s = json == null ? const AppSettings() : AppSettings.fromJson(json);
    Haptics.configure(enabled: s.hapticsOn, strength: s.hapticStrength);
    return s;
  }

  void _set(AppSettings next) {
    state = next;
    Haptics.configure(enabled: next.hapticsOn, strength: next.hapticStrength);
    ref.read(prefsStoreProvider).writeJson(key, next.toJson());
  }

  void setHaptics(bool on) => _set(state.copyWith(hapticsOn: on));
  void setHapticStrength(HapticStrength s) =>
      _set(state.copyWith(hapticStrength: s));
  void setReduceMotion(bool on) => _set(state.copyWith(reduceMotion: on));
  void setThemeMode(ThemeMode m) => _set(state.copyWith(themeMode: m));
  void setTextSize(TextSizeOption t) => _set(state.copyWith(textSize: t));
  void setShapes(bool on) => _set(state.copyWith(shapes: on));
}

final settingsProvider = NotifierProvider<SettingsController, AppSettings>(
  SettingsController.new,
);

/// Formes en plus des couleurs, réglage global. Un jeu qui a son propre
/// bouton « Formes » affiche les formes si l'un OU l'autre est actif.
final shapesProvider = Provider<bool>(
  (ref) => ref.watch(settingsProvider.select((s) => s.shapes)),
);

/// Animations réduites : réglage de l'appli OU du système.
///
/// `ZenPuzzleApp` surcharge `MediaQuery.disableAnimations`, donc le code
/// existant (`MediaQuery.disableAnimationsOf(context)`) en profite déjà.
extension ReduceMotionContext on BuildContext {
  bool get reduceMotion => MediaQuery.disableAnimationsOf(this);
}
