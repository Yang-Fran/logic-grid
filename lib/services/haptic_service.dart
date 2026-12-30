import 'package:flutter/services.dart';
import 'storage_service.dart';

/// Centralized haptic helper that respects the global Settings toggle.
class HapticService {
  static bool get enabled => StorageService.instance.loadHapticsEnabled();

  static void selection() {
    if (enabled) HapticFeedback.selectionClick();
  }

  static void light() {
    if (enabled) HapticFeedback.lightImpact();
  }

  static void medium() {
    if (enabled) HapticFeedback.mediumImpact();
  }

  static void heavy() {
    if (enabled) HapticFeedback.heavyImpact();
  }
}
