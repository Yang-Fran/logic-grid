import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Offline currency ("灵感点 ◆") awarded on wins and spent on logic hints.
/// Undo is ALWAYS free and never consumes Inspiration Points.
class CurrencyService {
  CurrencyService._();

  static final CurrencyService instance = CurrencyService._();

  static const _kBalanceKey = 'pref_inspiration_points';
  static const int starterBalance = 30;

  SharedPreferences? _prefs;
  final ValueNotifier<int> balanceNotifier = ValueNotifier<int>(starterBalance);

  int get balance => balanceNotifier.value;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    if (!_prefs!.containsKey(_kBalanceKey)) {
      await _prefs!.setInt(_kBalanceKey, starterBalance);
      balanceNotifier.value = starterBalance;
    } else {
      balanceNotifier.value = _prefs!.getInt(_kBalanceKey) ?? starterBalance;
    }
  }

  bool canAfford(int cost) => cost <= 0 || balance >= cost;

  Future<int> award(int amount) async {
    if (amount <= 0) return balance;
    final next = balance + amount;
    balanceNotifier.value = next;
    await _prefs?.setInt(_kBalanceKey, next);
    return next;
  }

  /// Atomically deducts [cost] if sufficient balance exists.
  /// Returns true on success, false if balance is insufficient.
  Future<bool> spend(int cost) async {
    if (cost <= 0) return true;
    if (balance < cost) return false;
    final next = balance - cost;
    balanceNotifier.value = next;
    await _prefs?.setInt(_kBalanceKey, next);
    return true;
  }

  Future<void> resetToStarter() async {
    balanceNotifier.value = starterBalance;
    await _prefs?.setInt(_kBalanceKey, starterBalance);
  }

  /// Standardized reward for logic/clear puzzles based on difficulty tier (1..4).
  static int rewardForPuzzle({
    required int tier,
    bool isNewBest = false,
  }) {
    final base = switch (tier.clamp(1, 4)) {
      1 => 5,
      2 => 12,
      3 => 25,
      _ => 40,
    };
    return base + (isNewBest ? 5 : 0);
  }

  /// Standardized reward for score-based arcade runs.
  static int rewardForArcade({
    required int score,
    bool isNewHigh = false,
  }) {
    if (score <= 0) return 0;
    final base = (score ~/ 150).clamp(2, 35);
    return base + (isNewHigh ? 5 : 0);
  }
}
