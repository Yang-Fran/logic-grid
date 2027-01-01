// 分位数标定脚本：为各游戏求解器的原始难度分构建统一 Elo 标定曲线。
//
// 用法：
//   dart run scripts/calibrate_rating.dart [样本数]
//
// 产出：把标定锚点打印为 Dart 常量，粘贴到各游戏引擎的标定表里。
// 本脚本只读，不修改任何游戏逻辑。
//
// 标定原理见 lib/services/puzzle_rating.dart 的 buildQuantileCalibration。

import 'dart:io';

import 'package:puzzle_collection/games/minesweeper/minesweeper_engine.dart';
import 'package:puzzle_collection/games/net/net_engine.dart';
import 'package:puzzle_collection/games/nonogram/nonogram_engine.dart';
import 'package:puzzle_collection/games/slitherlink/slitherlink_engine.dart';
import 'package:puzzle_collection/services/puzzle_rating.dart';

/// 每款游戏每个规格生成的样本数。
const int _samplesPerPreset = 24;

void main(List<String> args) {
  final perPreset = args.isNotEmpty ? (int.tryParse(args.first) ?? _samplesPerPreset) : _samplesPerPreset;

  stdout.writeln('=== 难度分位数标定 ===');
  stdout.writeln('每规格样本数: $perPreset');
  stdout.writeln('');

  final results = <String, _GameCalibration>{};

  results['nonogram'] = _calibrateNonogram(perPreset);
  results['slitherlink'] = _calibrateSlitherlink(perPreset);
  results['net'] = _calibrateNet(perPreset);
  results['minesweeper'] = _calibrateMinesweeper(perPreset);

  for (final entry in results.entries) {
    _report(entry.key, entry.value);
  }
}

class _GameCalibration {
  _GameCalibration(this.rawSamples, this.byPreset);

  /// 全规格混合的原始分样本。
  final List<int> rawSamples;

  /// 每个规格的原始分样本，用于检查规格间是否重叠。
  final Map<String, List<int>> byPreset;

  RatingCalibration build() => buildQuantileCalibration(rawSamples);
}

_GameCalibration _calibrateNonogram(int perPreset) {
  final all = <int>[];
  final byPreset = <String, List<int>>{};

  for (final variant in NonogramVariant.values) {
    for (final config in NonogramConfig.presetsFor(variant)) {
      final bucket = <int>[];
      for (var i = 0; i < perPreset; i++) {
        final puzzle = generateNonogramSync(config, seed: 1000 + i);
        bucket.add(puzzle.difficultyScore);
      }
      byPreset['${variant.name}/${config.id}'] = bucket;
      all.addAll(bucket);
    }
  }
  return _GameCalibration(all, byPreset);
}

_GameCalibration _calibrateSlitherlink(int perPreset) {
  final all = <int>[];
  final byPreset = <String, List<int>>{};

  final configs = <SlitherlinkConfig>[
    ...SlitherlinkConfig.presets,
    ...SlitherlinkConfig.hexPresets,
  ];

  for (final config in configs) {
    final bucket = <int>[];
    for (var i = 0; i < perPreset; i++) {
      final puzzle = generateSlitherlinkSync(config, seed: 2000 + i);
      bucket.add(puzzle.rating.difficultyScore);
    }
    byPreset['${config.variant.name}/${config.id}'] = bucket;
    all.addAll(bucket);
  }
  return _GameCalibration(all, byPreset);
}

_GameCalibration _calibrateNet(int perPreset) {
  final all = <int>[];
  final byPreset = <String, List<int>>{};

  for (final variant in NetVariant.values) {
    for (final config in NetConfig.presetsFor(variant)) {
      final bucket = <int>[];
      for (var i = 0; i < perPreset; i++) {
        final state = generateNetPuzzle(config, seed: 3000 + i);
        bucket.add(state.difficulty.score);
      }
      byPreset['${variant.name}/${config.id}'] = bucket;
      all.addAll(bucket);
    }
  }
  return _GameCalibration(all, byPreset);
}

_GameCalibration _calibrateMinesweeper(int perPreset) {
  final all = <int>[];
  final byPreset = <String, List<int>>{};

  for (final variant in MinesweeperVariant.values) {
    for (final config in MinesweeperConfig.presetsFor(variant)) {
      final bucket = <int>[];
      for (var i = 0; i < perPreset; i++) {
        final board = variant == MinesweeperVariant.classic
            ? generateNoGuessBoardSync(
                config: config,
                safeR: config.rows ~/ 2,
                safeC: config.cols ~/ 2,
                seed: 4000 + i,
              )
            : variant == MinesweeperVariant.hell
                ? generateHellBoardSync(config: config, seed: 4000 + i)
                : generateBrainburnerBoardSync(config: config, seed: 4000 + i);
        bucket.add(analyzeMinesweeperDifficulty(board).rawScore);
      }
      byPreset['${variant.name}/${config.id}'] = bucket;
      all.addAll(bucket);
    }
  }
  return _GameCalibration(all, byPreset);
}

void _report(String name, _GameCalibration data) {
  final samples = data.rawSamples;
  if (samples.isEmpty) {
    stdout.writeln('[$name] 无样本，跳过');
    return;
  }

  final sorted = List<int>.from(samples)..sort();
  final calibration = data.build();

  stdout.writeln('--- $name ---');
  stdout.writeln('样本总数: ${samples.length}');
  stdout.writeln('原始分范围: ${sorted.first} – ${sorted.last}');
  stdout.writeln('原始分中位: ${sorted[sorted.length ~/ 2]}');
  stdout.writeln('');

  stdout.writeln('各规格原始分中位数（检查规格间是否可区分）:');
  final presetNames = data.byPreset.keys.toList()..sort();
  for (final key in presetNames) {
    final bucket = List<int>.from(data.byPreset[key]!)..sort();
    final med = bucket[bucket.length ~/ 2];
    final mapped = calibration.map(med);
    stdout.writeln('  ${key.padRight(28)} 中位 $med'
        '  → rating $mapped (${PuzzleTier.fromRating(mapped).label})');
  }
  stdout.writeln('');

  stdout.writeln('标定锚点（粘贴到引擎标定表）:');
  stdout.writeln('  static const calibration = RatingCalibration([');
  for (final a in calibration.anchors) {
    stdout.writeln('    RatingAnchor(${a.rawScore}, ${a.rating}),');
  }
  stdout.writeln('  ]);');
  stdout.writeln('');

  // 校验：映射后的分布是否落在合理区间。
  final mappedSamples = [for (final s in samples) calibration.map(s)]..sort();
  final mappedMin = mappedSamples.first;
  final mappedMax = mappedSamples.last;
  final mappedMed = mappedSamples[mappedSamples.length ~/ 2];
  stdout.writeln('映射后 rating 范围: $mappedMin – $mappedMax，中位 $mappedMed');

  // 档位分布检查。
  final tierCount = <String, int>{};
  for (final r in mappedSamples) {
    final label = PuzzleTier.fromRating(r).label;
    tierCount[label] = (tierCount[label] ?? 0) + 1;
  }
  stdout.writeln('档位分布: ${tierCount.entries.map((e) => '${e.key} ${e.value}').join(' · ')}');
  stdout.writeln('');
}
