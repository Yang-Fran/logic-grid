import 'dart:math';

class SchulteConfig {
  const SchulteConfig({
    required this.id,
    required this.label,
    required this.size,
  });

  final String id;
  final String label;
  final int size;

  static const s3 = SchulteConfig(id: '3x3', label: '热身', size: 3);
  static const s4 = SchulteConfig(id: '4x4', label: '标准', size: 4);
  static const s5 = SchulteConfig(id: '5x5', label: '经典', size: 5);
  static const s6 = SchulteConfig(id: '6x6', label: '挑战', size: 6);

  static const presets = <SchulteConfig>[s3, s4, s5, s6];

  String get recordKey => 'schulte_$id';
  String get sizeText => '$size×$size';
  String get displayBadge => '$label · $sizeText';
}

class SchulteGameState {
  SchulteGameState({
    required this.size,
    required this.numbers,
  });

  factory SchulteGameState.generate(int size, {int? seed}) {
    final rng = Random(seed ?? DateTime.now().microsecondsSinceEpoch);
    final nums = List<int>.generate(size * size, (i) => i + 1);
    for (var i = nums.length - 1; i > 0; i--) {
      final j = rng.nextInt(i + 1);
      final t = nums[i];
      nums[i] = nums[j];
      nums[j] = t;
    }
    return SchulteGameState(size: size, numbers: nums);
  }

  final int size;
  final List<int> numbers;
  int nextExpected = 1;
  int mistakes = 0;

  int get total => size * size;
  bool get isWon => nextExpected > total;
  bool get hasStarted => nextExpected > 1 || mistakes > 0;

  /// Returns `true` if the tapped number matched [nextExpected].
  bool tapCell(int index) {
    if (isWon || index < 0 || index >= numbers.length) return false;
    if (numbers[index] == nextExpected) {
      nextExpected++;
      return true;
    } else {
      mistakes++;
      return false;
    }
  }
}
