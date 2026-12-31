import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Local persistent preferences for Water Sort (kept self-contained inside
/// `lib/games/watersort/` without touching shared storage services).
class WaterSortPrefs {
  WaterSortPrefs._();

  static final WaterSortPrefs instance = WaterSortPrefs._();

  static const _kColorSymbolsKey = 'pref_watersort_color_symbols';

  final ValueNotifier<bool> showColorSymbolsNotifier = ValueNotifier<bool>(true);
  bool _loaded = false;

  bool get showColorSymbols => showColorSymbolsNotifier.value;

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.containsKey(_kColorSymbolsKey)) {
      showColorSymbolsNotifier.value = prefs.getBool(_kColorSymbolsKey) ?? true;
    }
  }

  Future<void> setShowColorSymbols(bool enabled) async {
    showColorSymbolsNotifier.value = enabled;
    _loaded = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kColorSymbolsKey, enabled);
  }
}
