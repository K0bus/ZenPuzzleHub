import 'package:flutter/services.dart';

/// Intensité du retour haptique.
enum HapticStrength {
  light('Légère'),
  normal('Normale');

  const HapticStrength(this.label);
  final String label;
}

/// Retours haptiques discrets, réglables (voir `SettingsController`).
abstract final class Haptics {
  static bool enabled = true;
  static HapticStrength strength = HapticStrength.normal;

  static void configure({
    required bool enabled,
    required HapticStrength strength,
  }) {
    Haptics.enabled = enabled;
    Haptics.strength = strength;
  }

  static bool get _light => strength == HapticStrength.light;

  static void tap() {
    if (enabled) HapticFeedback.selectionClick();
  }

  static void tick() {
    if (!enabled) return;
    _light ? HapticFeedback.selectionClick() : HapticFeedback.lightImpact();
  }

  static void success() {
    if (!enabled) return;
    _light ? HapticFeedback.lightImpact() : HapticFeedback.mediumImpact();
  }

  static void error() {
    if (!enabled) return;
    _light ? HapticFeedback.mediumImpact() : HapticFeedback.heavyImpact();
  }
}
