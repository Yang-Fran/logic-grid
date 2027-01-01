import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// 玩家体感难度标注档位。
///
/// 仅用于开发期难度标定，不对正式玩家开放。
enum CalibrationLabel {
  easy('轻松', 0),
  medium('有点难', 1),
  hard('很难', 2);

  const CalibrationLabel(this.text, this.level);

  final String text;
  final int level;
}

/// 一条体感标注样本。
///
/// 关键设计：保存的是**题目定义本身**（行列线索）而非当前求解器的特征值。
/// 这样后续新增或修改难度指标时，可以用同一批标注重新计算特征，
/// 无需重新收集数据。
class CalibrationSample {
  const CalibrationSample({
    required this.gameId,
    required this.configId,
    required this.variant,
    required this.rows,
    required this.cols,
    required this.rowClues,
    required this.colClues,
    required this.solverScore,
    required this.elapsedSeconds,
    required this.hintsUsed,
    required this.usedUndo,
    required this.resumed,
    required this.label,
    required this.timestamp,
  });

  final String gameId;
  final String configId;
  final String variant;
  final int rows;
  final int cols;
  final List<List<int>> rowClues;
  final List<List<int>> colClues;

  /// 采集当时的求解器评分，仅用于对比新模型是否优于旧模型。
  final int solverScore;

  /// 通关用时（秒）。受中断影响，仅作辅助特征。
  final int elapsedSeconds;
  final int hintsUsed;
  final bool usedUndo;

  /// 是否从存档续玩——续玩样本的用时不完整。
  final bool resumed;

  final CalibrationLabel label;
  final int timestamp;

  Map<String, dynamic> toJson() => {
        'game': gameId,
        'config': configId,
        'variant': variant,
        'rows': rows,
        'cols': cols,
        'rowClues': rowClues,
        'colClues': colClues,
        'solverScore': solverScore,
        'elapsed': elapsedSeconds,
        'hints': hintsUsed,
        'undo': usedUndo,
        'resumed': resumed,
        'label': label.level,
        'ts': timestamp,
      };

  static CalibrationSample fromJson(Map<String, dynamic> json) {
    List<List<int>> parseClues(Object? raw) {
      if (raw is! List) return const [];
      return [
        for (final line in raw)
          if (line is List) [for (final v in line) (v as num).toInt()],
      ];
    }

    final level = (json['label'] as num?)?.toInt() ?? 0;
    return CalibrationSample(
      gameId: json['game'] as String? ?? '',
      configId: json['config'] as String? ?? '',
      variant: json['variant'] as String? ?? '',
      rows: (json['rows'] as num?)?.toInt() ?? 0,
      cols: (json['cols'] as num?)?.toInt() ?? 0,
      rowClues: parseClues(json['rowClues']),
      colClues: parseClues(json['colClues']),
      solverScore: (json['solverScore'] as num?)?.toInt() ?? 0,
      elapsedSeconds: (json['elapsed'] as num?)?.toInt() ?? 0,
      hintsUsed: (json['hints'] as num?)?.toInt() ?? 0,
      usedUndo: json['undo'] as bool? ?? false,
      resumed: json['resumed'] as bool? ?? false,
      label: CalibrationLabel.values.firstWhere(
        (l) => l.level == level,
        orElse: () => CalibrationLabel.medium,
      ),
      timestamp: (json['ts'] as num?)?.toInt() ?? 0,
    );
  }
}

/// 难度标定数据采集。
///
/// 开发期工具：通关后询问「这题难吗」，把体感标注与题目定义一起落盘，
/// 攒够样本后从设置页导出 JSON，离线拟合难度权重。
class CalibrationService {
  CalibrationService._();

  static final CalibrationService instance = CalibrationService._();

  static const _kSamples = 'calibration_samples_v1';
  static const _kEnabled = 'calibration_enabled';

  SharedPreferences? _prefs;
  final List<CalibrationSample> _samples = [];

  List<CalibrationSample> get samples => List.unmodifiable(_samples);

  int get count => _samples.length;

  Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
    _samples
      ..clear()
      ..addAll(_load());
  }

  bool get enabled => _prefs?.getBool(_kEnabled) ?? true;

  Future<void> setEnabled(bool value) async {
    await _prefs?.setBool(_kEnabled, value);
  }

  List<CalibrationSample> _load() {
    final raw = _prefs?.getString(_kSamples);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return [
        for (final item in decoded)
          if (item is Map<String, dynamic>)
            CalibrationSample.fromJson(item),
      ];
    } catch (_) {
      return [];
    }
  }

  Future<void> add(CalibrationSample sample) async {
    _samples.add(sample);
    await _persist();
  }

  Future<void> clear() async {
    _samples.clear();
    await _prefs?.remove(_kSamples);
  }

  Future<void> _persist() async {
    await _prefs?.setString(
      _kSamples,
      jsonEncode([for (final s in _samples) s.toJson()]),
    );
  }

  /// 导出为可复制的 JSON 文本。
  ///
  /// 附带版本号与导出时间，便于离线脚本校验。
  String exportJson() {
    return const JsonEncoder.withIndent('  ').convert({
      'version': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'count': _samples.length,
      'samples': [for (final s in _samples) s.toJson()],
    });
  }

  /// 各档位样本数，用于判断标注分布是否失衡。
  Map<CalibrationLabel, int> get labelCounts {
    final counts = {for (final l in CalibrationLabel.values) l: 0};
    for (final s in _samples) {
      counts[s.label] = (counts[s.label] ?? 0) + 1;
    }
    return counts;
  }
}
