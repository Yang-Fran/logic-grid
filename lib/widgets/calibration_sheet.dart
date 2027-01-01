import 'package:flutter/material.dart';

import '../services/calibration_service.dart';
import '../services/haptic_service.dart';

/// 难度标定采集弹窗。
///
/// 设计原则：**不问「难度几档」，只问「难不难」**。
/// 标注越简单，噪声越低——玩家不需要理解评分维度，凭直觉点一个即可。
///
/// 返回玩家选择的档位；直接关闭弹窗返回 null（视为放弃标注，不落盘）。
Future<CalibrationLabel?> showCalibrationSheet(
  BuildContext context, {
  required String configLabel,
}) {
  final cs = Theme.of(context).colorScheme;
  return showDialog<CalibrationLabel>(
    context: context,
    barrierDismissible: true,
    builder: (dialogContext) {
      return Dialog(
        backgroundColor: cs.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
          side: BorderSide(color: cs.outlineVariant, width: 1.2),
        ),
        insetPadding: const EdgeInsets.symmetric(horizontal: 28),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: cs.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: Text(
                      '标定',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: cs.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      configLabel,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                '这题玩起来难吗？',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: cs.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '凭感觉点，不用纠结。用来校准难度评分。',
                style: TextStyle(
                  fontSize: 11.5,
                  color: cs.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  for (final label in CalibrationLabel.values) ...[
                    if (label != CalibrationLabel.values.first)
                      const SizedBox(width: 8),
                    Expanded(
                      child: _LabelButton(
                        label: label,
                        onTap: () {
                          HapticService.selection();
                          Navigator.of(dialogContext).pop(label);
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _LabelButton extends StatelessWidget {
  const _LabelButton({required this.label, required this.onTap});

  final CalibrationLabel label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(4),
        side: BorderSide(color: cs.outlineVariant),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(4),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Center(
            child: Text(
              label.text,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: cs.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
