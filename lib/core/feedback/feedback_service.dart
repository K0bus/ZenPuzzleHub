import 'package:flutter/services.dart';

/// Retours haptiques discrets.
abstract final class Haptics {
  static void tap() => HapticFeedback.selectionClick();
  static void tick() => HapticFeedback.lightImpact();
  static void success() => HapticFeedback.mediumImpact();
  static void error() => HapticFeedback.heavyImpact();
}
