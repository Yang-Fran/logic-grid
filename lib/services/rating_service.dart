import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Thin achievement tier unlocked by Peak Rating (historical high).
enum RatingAchievement {
  none('未解锁', 0),
  bronzeTrophy('铜杯', 1200),
  silverTrophy('银杯', 1500),
  goldTrophy('金杯', 1800),
  crown('皇冠', 2100);

  const RatingAchievement(this.label, this.threshold);

  final String label;
  final int threshold;

  static RatingAchievement fromPeakRating(int peakRating, {required bool hasPlayed}) {
    if (!hasPlayed) return RatingAchievement.none;
    if (peakRating >= crown.threshold) return RatingAchievement.crown;
    if (peakRating >= goldTrophy.threshold) return RatingAchievement.goldTrophy;
    if (peakRating >= silverTrophy.threshold) return RatingAchievement.silverTrophy;
    if (peakRating >= bronzeTrophy.threshold) return RatingAchievement.bronzeTrophy;
    return RatingAchievement.none;
  }
}

/// Current rank label derived from active rating.
enum RatingTier {
  novice('初阶', 0),
  adept('进阶', 1200),
  refined('精研', 1500),
  master('大师', 1800),
  grandmaster('宗师', 2100);

  const RatingTier(this.label, this.minRating);

  final String label;
  final int minRating;

  static RatingTier fromRating(int rating) {
    if (rating >= grandmaster.minRating) return RatingTier.grandmaster;
    if (rating >= master.minRating) return RatingTier.master;
    if (rating >= refined.minRating) return RatingTier.refined;
    if (rating >= adept.minRating) return RatingTier.adept;
    return RatingTier.novice;
  }
}

/// Per-game rating snapshot persisted in SharedPreferences.
class GameRating {
  const GameRating({
    this.rating = RatingService.initialRating,
    this.peakRating = RatingService.initialRating,
    this.rankedGames = 0,
    this.wins = 0,
  });

  final int rating;
  final int peakRating;
  final int rankedGames;
  final int wins;

  bool get hasPlayed => rankedGames > 0;
  bool get isProvisional => rankedGames < RatingService.provisionalGames;
  RatingTier get tier => RatingTier.fromRating(rating);
  RatingAchievement get achievement =>
      RatingAchievement.fromPeakRating(peakRating, hasPlayed: hasPlayed);

  Map<String, dynamic> toJson() => {
        'rating': rating,
        'peakRating': peakRating,
        'rankedGames': rankedGames,
        'wins': wins,
      };

  factory GameRating.fromJson(Map<String, dynamic> json) {
    final r = (json['rating'] as int?) ?? RatingService.initialRating;
    final peak = (json['peakRating'] as int?) ?? r;
    return GameRating(
      rating: r,
      peakRating: math.max(r, peak),
      rankedGames: (json['rankedGames'] as int?) ?? 0,
      wins: (json['wins'] as int?) ?? 0,
    );
  }
}

/// Outcome returned after settling a rated puzzle or run.
class RatingUpdateResult {
  const RatingUpdateResult({
    required this.previous,
    required this.current,
    required this.delta,
    required this.unlockedNewAchievement,
    this.isShadow = false,
  });

  final GameRating previous;
  final GameRating current;
  final int delta;
  final bool unlockedNewAchievement;

  /// 本次结算是否为影子模式（只计算、未写入存档）。
  ///
  /// 为 `true` 时 UI 不应展示「排位分 +N」这类会误导玩家的文案。
  final bool isShadow;

  RatingAchievement get achievement => current.achievement;
}

/// Platform-wide per-game Elo-like Rating & thin achievement service.
///
/// Each game is rated independently by [gameId] (e.g. `'nonogram'`, `'slitherlink'`, `'net'`).
/// Supports solver-graded puzzle difficulty matching, peak-rating trophy/crown milestones,
/// and per-game Rating reset from each game's Hub.
class RatingService {
  RatingService._();

  static final RatingService instance = RatingService._();

  static const int initialRating = 1000;
  static const int minRating = 400;
  static const int maxRating = 3000;
  static const int provisionalGames = 8;
  static const _kPrefix = 'rating_';

  SharedPreferences? _prefs;

  /// 影子模式：为 `true` 时 [recordResult] 照常计算并返回结果，但**不写入存档**。
  ///
  /// 难度标定尚未稳定前应保持开启——排位分一旦落盘就只能靠清档回滚。
  /// 标定数据确认合理后改为 `false`。
  ///
  /// 暴露为实例字段而非编译期常量，便于测试覆盖两种状态。
  bool shadowMode = true;

  /// Incremented on every mutation so Hub/Home widgets can listen cleanly.
  final ValueNotifier<int> versionNotifier = ValueNotifier<int>(0);

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  GameRating getRating(String gameId) {
    final raw = _prefs?.getString('$_kPrefix$gameId');
    if (raw == null || raw.isEmpty) return const GameRating();
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return GameRating.fromJson(decoded);
    } catch (_) {
      return const GameRating();
    }
  }

  /// Recommended solver difficulty interval `(min, max)` for Ranked matchmaking.
  ({int min, int max}) targetDifficultyRange(String gameId) {
    final current = getRating(gameId).rating;
    final min = (current - 80).clamp(600, 2600);
    final max = (current + 120).clamp(min + 120, 2800);
    return (min: min, max: max);
  }

  /// Settles a rated match against a puzzle with solver-graded [puzzleRating].
  ///
  /// - [hintsUsed] gently discounts the performance score (clean win = full credit).
  /// - [mistakes] applies a small deduction for errors/wrong moves.
  /// - [speedBonus] is clamped to `[-0.15, 0.15]` so logic puzzles never degenerate
  ///   into pure speed clicking while still rewarding crisp execution.
  Future<RatingUpdateResult> recordResult({
    required String gameId,
    required int puzzleRating,
    required bool won,
    int hintsUsed = 0,
    int mistakes = 0,
    double speedBonus = 0.0,
  }) async {
    final prev = getRating(gameId);
    final expected =
        1.0 / (1.0 + math.pow(10.0, (puzzleRating - prev.rating) / 400.0));

    final k = prev.isProvisional
        ? 48.0
        : (prev.rating >= 1800 ? 20.0 : 28.0);

    double actualScore;
    if (won) {
      final hintPenalty = (hintsUsed.clamp(0, 6)) * 0.14;
      final mistakePenalty = (mistakes.clamp(0, 6)) * 0.05;
      final speedMod = speedBonus.clamp(-0.15, 0.15);
      actualScore = (1.0 - hintPenalty - mistakePenalty + speedMod)
          .clamp(0.35, 1.12);
    } else {
      actualScore = 0.0;
    }

    var rawDelta = (k * (actualScore - expected)).round();

    // Clean, hint-free wins should never lose rating even on easier puzzles.
    if (won && hintsUsed == 0 && rawDelta < 1) {
      rawDelta = 1;
    }
    // Abandoning/losing should never grant positive rating.
    if (!won && rawDelta > 0) {
      rawDelta = 0;
    }

    final nextRating = (prev.rating + rawDelta).clamp(minRating, maxRating);
    final nextPeak =
        prev.hasPlayed ? math.max(prev.peakRating, nextRating) : nextRating;
    final next = GameRating(
      rating: nextRating,
      peakRating: nextPeak,
      rankedGames: prev.rankedGames + 1,
      wins: prev.wins + (won ? 1 : 0),
    );

    if (!shadowMode) {
      await _save(gameId, next);
    }

    final unlocked = next.achievement.index > prev.achievement.index;
    return RatingUpdateResult(
      previous: prev,
      current: next,
      delta: nextRating - prev.rating,
      unlockedNewAchievement: unlocked,
      isShadow: shadowMode,
    );
  }

  /// Completely resets a single game's Rating, Peak Rating, and Trophy/Crown.
  /// Does not affect other games or Inspiration Points.
  Future<void> resetGame(String gameId) async {
    await _prefs?.remove('$_kPrefix$gameId');
    versionNotifier.value++;
  }

  /// Clears all per-game ratings across the app.
  Future<void> clearAll() async {
    final prefs = _prefs;
    if (prefs == null) return;
    final keys = prefs.getKeys().where((k) => k.startsWith(_kPrefix)).toList();
    for (final k in keys) {
      await prefs.remove(k);
    }
    versionNotifier.value++;
  }

  Future<void> _save(String gameId, GameRating rating) async {
    await _prefs?.setString('$_kPrefix$gameId', jsonEncode(rating.toJson()));
    versionNotifier.value++;
  }
}
