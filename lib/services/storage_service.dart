import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/app_theme.dart';

class GameRecord {
  const GameRecord({
    this.bestSeconds,
    this.wins = 0,
    this.losses = 0,
    this.streak = 0,
    this.bestStreak = 0,
    this.bestThreeBvPerSec,
    this.perfectWins = 0,
    this.totalMinesCleared = 0,
  });

  final int? bestSeconds;
  final int wins;
  final int losses;
  final int streak;
  final int bestStreak;
  final double? bestThreeBvPerSec;
  final int perfectWins;
  final int totalMinesCleared;

  int get totalGames => wins + losses;
  double get winRate => totalGames == 0 ? 0.0 : wins / totalGames;
  double get perfectRate => wins == 0 ? 0.0 : perfectWins / wins;

  Map<String, dynamic> toJson() => {
        'bestSeconds': bestSeconds,
        'wins': wins,
        'losses': losses,
        'streak': streak,
        'bestStreak': bestStreak,
        'bestThreeBvPerSec': bestThreeBvPerSec,
        'perfectWins': perfectWins,
        'totalMinesCleared': totalMinesCleared,
      };

  factory GameRecord.fromJson(Map<String, dynamic> json) {
    return GameRecord(
      bestSeconds: json['bestSeconds'] as int?,
      wins: (json['wins'] as int?) ?? 0,
      losses: (json['losses'] as int?) ?? 0,
      streak: (json['streak'] as int?) ?? 0,
      bestStreak: (json['bestStreak'] as int?) ?? 0,
      bestThreeBvPerSec: (json['bestThreeBvPerSec'] as num?)?.toDouble(),
      perfectWins: (json['perfectWins'] as int?) ?? 0,
      totalMinesCleared: (json['totalMinesCleared'] as int?) ?? 0,
    );
  }
}

class ArcadeRecord {
  const ArcadeRecord({
    this.highScore = 0,
    this.bestStage = 0,
    this.bestCombo = 0,
    this.totalBricksDestroyed = 0,
    this.gamesPlayed = 0,
  });

  final int highScore;
  final int bestStage;
  final int bestCombo;
  final int totalBricksDestroyed;
  final int gamesPlayed;

  Map<String, dynamic> toJson() => {
        'highScore': highScore,
        'bestStage': bestStage,
        'bestCombo': bestCombo,
        'totalBricksDestroyed': totalBricksDestroyed,
        'gamesPlayed': gamesPlayed,
      };

  factory ArcadeRecord.fromJson(Map<String, dynamic> json) {
    return ArcadeRecord(
      highScore: (json['highScore'] as int?) ?? 0,
      bestStage: (json['bestStage'] as int?) ?? 0,
      bestCombo: (json['bestCombo'] as int?) ?? 0,
      totalBricksDestroyed: (json['totalBricksDestroyed'] as int?) ?? 0,
      gamesPlayed: (json['gamesPlayed'] as int?) ?? 0,
    );
  }
}

class WinRecordOutcome {
  const WinRecordOutcome({
    required this.record,
    required this.isNewBest,
    required this.previousBest,
  });

  final GameRecord record;
  final bool isNewBest;
  final int? previousBest;
}

class StorageService {
  StorageService._();

  static final StorageService instance = StorageService._();

  SharedPreferences? _prefs;

  static const _kThemeMode = 'pref_theme_mode';
  static const _kAccent = 'pref_accent';
  static const _kNonogramAutoCross = 'pref_nonogram_auto_cross';
  static const _kMinesInputMode = 'pref_mines_input_mode';
  static const _kSlitherInputMode = 'pref_slither_input_mode';
  static const _kBreakoutPowerStyle = 'pref_breakout_power_style';
  static const _kHapticsEnabled = 'pref_haptics_enabled';
  static const _kFavorites = 'pref_favorites';
  static const _kRecordPrefix = 'record_';
  static const _kArcadePrefix = 'arcade_';
  static const _kSavePrefix = 'save_';

  Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  // --- Theme ---

  ThemeMode loadThemeMode() {
    final val = _prefs?.getString(_kThemeMode);
    if (val == 'dark') return ThemeMode.dark;
    return ThemeMode.light;
  }

  Future<void> saveThemeMode(ThemeMode mode) async {
    await _prefs?.setString(
      _kThemeMode,
      mode == ThemeMode.dark ? 'dark' : 'light',
    );
  }

  AppAccent loadAccent() {
    final name = _prefs?.getString(_kAccent);
    for (final a in AppAccent.values) {
      if (a.name == name) return a;
    }
    return AppAccent.indigo;
  }

  Future<void> saveAccent(AppAccent accent) async {
    await _prefs?.setString(_kAccent, accent.name);
  }

  // --- Settings ---

  bool loadNonogramAutoCross() {
    return _prefs?.getBool(_kNonogramAutoCross) ?? true;
  }

  Future<void> saveNonogramAutoCross(bool enabled) async {
    await _prefs?.setBool(_kNonogramAutoCross, enabled);
  }

  String loadMinesInputMode() {
    return _prefs?.getString(_kMinesInputMode) ?? 'tapReveal';
  }

  Future<void> saveMinesInputMode(String modeName) async {
    await _prefs?.setString(_kMinesInputMode, modeName);
  }

  /// 'line' (tap line, long-press cross) or 'cross' (tap cross, long-press line)
  String loadSlitherInputMode() {
    return _prefs?.getString(_kSlitherInputMode) ?? 'line';
  }

  Future<void> saveSlitherInputMode(String modeName) async {
    await _prefs?.setString(_kSlitherInputMode, modeName);
  }

  /// 'icon' or 'letter'
  String loadBreakoutPowerStyle() {
    return _prefs?.getString(_kBreakoutPowerStyle) ?? 'icon';
  }

  Future<void> saveBreakoutPowerStyle(String style) async {
    await _prefs?.setString(_kBreakoutPowerStyle, style);
  }

  bool loadHapticsEnabled() {
    return _prefs?.getBool(_kHapticsEnabled) ?? true;
  }

  Future<void> saveHapticsEnabled(bool enabled) async {
    await _prefs?.setBool(_kHapticsEnabled, enabled);
  }

  Set<String> loadFavorites() {
    return (_prefs?.getStringList(_kFavorites) ?? const []).toSet();
  }

  Future<void> toggleFavorite(String gameId) async {
    final favs = loadFavorites();
    if (!favs.add(gameId)) {
      favs.remove(gameId);
    }
    await _prefs?.setStringList(_kFavorites, favs.toList());
  }

  Future<void> clearAllSaves() async {
    final keys = _prefs?.getKeys().where((k) => k.startsWith(_kSavePrefix)).toList() ?? [];
    for (final k in keys) {
      await _prefs?.remove(k);
    }
  }

  Future<void> clearAllRecords() async {
    final keys = _prefs?.getKeys().where(
          (k) => k.startsWith(_kRecordPrefix) || k.startsWith(_kArcadePrefix),
        ).toList() ??
        [];
    for (final k in keys) {
      await _prefs?.remove(k);
    }
  }

  // --- Logic Puzzle Records ---

  GameRecord getRecord(String key) {
    final raw = _prefs?.getString('$_kRecordPrefix$key');
    if (raw == null) return const GameRecord();
    try {
      return GameRecord.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const GameRecord();
    }
  }

  Future<WinRecordOutcome> recordWin(
    String key,
    int elapsedSeconds, {
    double? threeBvPerSec,
    bool isPerfect = false,
    int minesCleared = 0,
  }) async {
    final prev = getRecord(key);
    final isNewBest =
        prev.bestSeconds == null || elapsedSeconds < prev.bestSeconds!;
    final nextStreak = prev.streak + 1;
    final nextBestStreak =
        nextStreak > prev.bestStreak ? nextStreak : prev.bestStreak;
    double? next3bv = prev.bestThreeBvPerSec;
    if (threeBvPerSec != null &&
        (next3bv == null || threeBvPerSec > next3bv)) {
      next3bv = threeBvPerSec;
    }
    final updated = GameRecord(
      bestSeconds: isNewBest ? elapsedSeconds : prev.bestSeconds,
      wins: prev.wins + 1,
      losses: prev.losses,
      streak: nextStreak,
      bestStreak: nextBestStreak,
      bestThreeBvPerSec: next3bv,
      perfectWins: prev.perfectWins + (isPerfect ? 1 : 0),
      totalMinesCleared: prev.totalMinesCleared + minesCleared,
    );
    await _prefs?.setString(
      '$_kRecordPrefix$key',
      jsonEncode(updated.toJson()),
    );
    return WinRecordOutcome(
      record: updated,
      isNewBest: isNewBest,
      previousBest: prev.bestSeconds,
    );
  }

  Future<void> recordLoss(String key) async {
    final prev = getRecord(key);
    final updated = GameRecord(
      bestSeconds: prev.bestSeconds,
      wins: prev.wins,
      losses: prev.losses + 1,
      streak: 0,
      bestStreak: prev.bestStreak,
      bestThreeBvPerSec: prev.bestThreeBvPerSec,
      perfectWins: prev.perfectWins,
      totalMinesCleared: prev.totalMinesCleared,
    );
    await _prefs?.setString(
      '$_kRecordPrefix$key',
      jsonEncode(updated.toJson()),
    );
  }

  // --- Arcade Records ---

  ArcadeRecord getArcadeRecord(String key) {
    final raw = _prefs?.getString('$_kArcadePrefix$key');
    if (raw == null) return const ArcadeRecord();
    try {
      return ArcadeRecord.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const ArcadeRecord();
    }
  }

  Future<({ArcadeRecord record, bool isNewHigh})> recordArcadeRun(
    String key, {
    required int score,
    required int stageReached,
    required int maxCombo,
    required int bricksDestroyed,
  }) async {
    final prev = getArcadeRecord(key);
    final isNewHigh = score > prev.highScore;
    final updated = ArcadeRecord(
      highScore: isNewHigh ? score : prev.highScore,
      bestStage: stageReached > prev.bestStage ? stageReached : prev.bestStage,
      bestCombo: maxCombo > prev.bestCombo ? maxCombo : prev.bestCombo,
      totalBricksDestroyed: prev.totalBricksDestroyed + bricksDestroyed,
      gamesPlayed: prev.gamesPlayed + 1,
    );
    await _prefs?.setString(
      '$_kArcadePrefix$key',
      jsonEncode(updated.toJson()),
    );
    return (record: updated, isNewHigh: isNewHigh);
  }

  // --- In-progress board saves ---

  bool hasSave(String gameId) {
    return _prefs?.containsKey('$_kSavePrefix$gameId') ?? false;
  }

  Map<String, dynamic>? loadSave(String gameId) {
    final raw = _prefs?.getString('$_kSavePrefix$gameId');
    if (raw == null) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  Future<void> writeSave(String gameId, Map<String, dynamic> data) async {
    await _prefs?.setString('$_kSavePrefix$gameId', jsonEncode(data));
  }

  Future<void> clearSave(String gameId) async {
    await _prefs?.remove('$_kSavePrefix$gameId');
  }
}

String formatDuration(int seconds) {
  final m = (seconds ~/ 60).toString().padLeft(2, '0');
  final s = (seconds % 60).toString().padLeft(2, '0');
  return '$m:$s';
}
