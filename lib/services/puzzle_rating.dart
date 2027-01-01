import 'dart:math' as math;

/// 跨游戏统一的题目难度档位。
///
/// 全部 18 款游戏共用同一套标签与同一套分界点，保证「入门」在扫雷、数织、
/// 数回、旋转接线里的体感一致。旧的各游戏私有标签（进阶 / 熟练 / 硬核 /
/// 专家混用）不再对外展示。
enum PuzzleTier {
  entry('入门', 0),
  standard('标准', 1000),
  advanced('进阶', 1250),
  expert('专家', 1500),
  master('大师', 1750),
  grandmaster('宗师', 2000);

  const PuzzleTier(this.label, this.minRating);

  /// 对外展示的中文标签。
  final String label;

  /// 该档位在统一 Elo 量纲上的下界（含）。
  final int minRating;

  static PuzzleTier fromRating(int rating) {
    var result = PuzzleTier.entry;
    for (final tier in PuzzleTier.values) {
      if (rating >= tier.minRating) result = tier;
    }
    return result;
  }

  /// 下一档位；已是最高档时返回 `null`。
  PuzzleTier? get next {
    final i = index + 1;
    return i < PuzzleTier.values.length ? PuzzleTier.values[i] : null;
  }
}

/// 统一的题目难度评级。
///
/// [rating] 是**唯一**允许对外展示、允许喂给 `RatingService.recordResult`
/// 的难度数值，量纲与 Elo 一致（`RatingService.initialRating` = 1000）。
///
/// [rawScore] 保留各游戏求解器自己的原始分数（如 Net 的 90–850、
/// Nonogram 的 800–2400）。它**不进结算界面**，只供帮助页、调试与标定使用。
class PuzzleRating {
  const PuzzleRating({
    required this.rating,
    required this.rawScore,
    required this.source,
    this.factors = const <String, num>{},
  });

  /// 统一 Elo 量纲难度分，范围 [minRating, maxRating]。
  final int rating;

  /// 各游戏求解器输出的原始分，量纲因游戏而异，不具备跨游戏可比性。
  final int rawScore;

  /// 产出该评分的标定来源，见 [RatingSource]。
  final RatingSource source;

  /// 各游戏自己的难度因子（如传播轮数、假设步数、线索密度），仅供调试。
  final Map<String, num> factors;

  /// 统一量纲下限。
  static const int minRating = 600;

  /// 统一量纲上限。
  static const int maxRating = 2600;

  /// 未知难度时的中性值，与 `RatingService.initialRating` 对齐。
  static const int neutralRating = 1000;

  PuzzleTier get tier => PuzzleTier.fromRating(rating);

  /// 是否由真实标定产出（而非兜底估算）。
  bool get isCalibrated => source == RatingSource.calibrated;

  PuzzleRating copyWith({
    int? rating,
    int? rawScore,
    RatingSource? source,
    Map<String, num>? factors,
  }) {
    return PuzzleRating(
      rating: rating ?? this.rating,
      rawScore: rawScore ?? this.rawScore,
      source: source ?? this.source,
      factors: factors ?? this.factors,
    );
  }

  Map<String, dynamic> toJson() => {
        'rating': rating,
        'rawScore': rawScore,
        'source': source.name,
        'factors': factors,
      };

  factory PuzzleRating.fromJson(Map<String, dynamic> json) {
    final rawFactors = json['factors'];
    final factors = <String, num>{};
    if (rawFactors is Map) {
      for (final entry in rawFactors.entries) {
        final v = entry.value;
        if (v is num) factors[entry.key.toString()] = v;
      }
    }
    return PuzzleRating(
      rating: ((json['rating'] as num?)?.round() ?? neutralRating)
          .clamp(minRating, maxRating),
      rawScore: (json['rawScore'] as num?)?.round() ?? 0,
      source: RatingSource.fromName(json['source'] as String?),
      factors: factors,
    );
  }

  @override
  String toString() =>
      'PuzzleRating($rating · ${tier.label}, raw=$rawScore, ${source.name})';
}

/// [PuzzleRating] 的产出方式。
enum RatingSource {
  /// 经过分位数标定，可直接用于排位结算。
  calibrated('已标定'),

  /// 标定表缺失，用原始分线性兜底，**不应**用于排位结算。
  fallback('未标定'),

  /// 该游戏不产出题目难度（街机计分类），排位分不适用。
  notApplicable('不适用');

  const RatingSource(this.label);

  final String label;

  static RatingSource fromName(String? name) {
    for (final s in RatingSource.values) {
      if (s.name == name) return s;
    }
    return RatingSource.fallback;
  }
}

/// 把各游戏求解器的原始分映射到统一 Elo 量纲的标定曲线。
///
/// 采用**分段线性分位数映射**：标定表给出若干 `(rawScore, rating)` 锚点，
/// 锚点之间线性插值。相比手写阈值（如 `if (score < 180)`），分位数锚点能
/// 保证每款游戏的难度分布落在同一套区间内，避免某款游戏整体偏难或偏易。
class RatingCalibration {
  RatingCalibration(List<RatingAnchor> anchors)
      : assert(anchors.length >= 2, '标定曲线至少需要两个锚点'),
        anchors = List<RatingAnchor>.unmodifiable(anchors);

  /// 按 rawScore 升序排列的锚点。
  final List<RatingAnchor> anchors;

  /// 原始分下限。
  int get minRaw => anchors.first.rawScore;

  /// 原始分上限。
  int get maxRaw => anchors.last.rawScore;

  /// 将原始分映射到统一 rating。
  int map(int rawScore) {
    if (rawScore <= anchors.first.rawScore) return anchors.first.rating;
    if (rawScore >= anchors.last.rawScore) return anchors.last.rating;

    for (var i = 0; i < anchors.length - 1; i++) {
      final a = anchors[i];
      final b = anchors[i + 1];
      if (rawScore >= a.rawScore && rawScore <= b.rawScore) {
        final span = b.rawScore - a.rawScore;
        if (span == 0) return a.rating;
        final t = (rawScore - a.rawScore) / span;
        final rating = a.rating + (b.rating - a.rating) * t;
        return rating.round().clamp(PuzzleRating.minRating, PuzzleRating.maxRating);
      }
    }
    return anchors.last.rating;
  }

  /// 产出带标定来源的 [PuzzleRating]。
  PuzzleRating apply(
    int rawScore, {
    Map<String, num> factors = const <String, num>{},
  }) {
    return PuzzleRating(
      rating: map(rawScore),
      rawScore: rawScore,
      source: RatingSource.calibrated,
      factors: factors,
    );
  }
}

/// 标定曲线上的一个锚点。
class RatingAnchor {
  const RatingAnchor(this.rawScore, this.rating);

  final int rawScore;
  final int rating;
}

/// 由一组原始分样本自动构建分位数标定曲线。
///
/// [samples] 必须是同一款游戏在**全规格范围**内生成的代表性样本，否则
/// 标定出的分布会偏离真实体验。
///
/// [targetRatings] 定义各分位点映射到的统一 rating，默认对应
/// 5% / 25% / 50% / 75% / 95% 五个分位。
RatingCalibration buildQuantileCalibration(
  List<int> samples, {
  List<double> quantiles = const [0.05, 0.25, 0.50, 0.75, 0.95],
  List<int> targetRatings = const [800, 1000, 1250, 1550, 1900],
}) {
  assert(samples.length >= 2, '样本量不足，无法标定');
  assert(quantiles.length == targetRatings.length, '分位点与目标分数量必须一致');

  final sorted = List<int>.from(samples)..sort();
  final anchors = <RatingAnchor>[];

  for (var i = 0; i < quantiles.length; i++) {
    final q = quantiles[i].clamp(0.0, 1.0);
    final pos = q * (sorted.length - 1);
    final lo = pos.floor();
    final hi = math.min(sorted.length - 1, lo + 1);
    final frac = pos - lo;
    final raw = (sorted[lo] + (sorted[hi] - sorted[lo]) * frac).round();
    anchors.add(RatingAnchor(raw, targetRatings[i]));
  }

  // 锚点 rawScore 必须严格递增，否则插值退化。
  final deduped = <RatingAnchor>[anchors.first];
  for (var i = 1; i < anchors.length; i++) {
    if (anchors[i].rawScore > deduped.last.rawScore) {
      deduped.add(anchors[i]);
    }
  }

  if (deduped.length < 2) {
    // 样本完全集中，无法构建曲线，退化为常数标定。
    return RatingCalibration([
      RatingAnchor(sorted.first, targetRatings.first),
      RatingAnchor(sorted.last + 1, targetRatings.last),
    ]);
  }

  return RatingCalibration(deduped);
}
