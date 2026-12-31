import 'package:flutter/material.dart';
import '../services/haptic_service.dart';
import '../services/rating_service.dart';

/// Crisp Swiss-geometric trophy / crown emblem for thin Rating achievements.
class RatingAchievementBadge extends StatelessWidget {
  const RatingAchievementBadge({
    super.key,
    required this.achievement,
    this.size = 16,
    this.showLabel = false,
  });

  final RatingAchievement achievement;
  final double size;
  final bool showLabel;

  Color _accentColor(ColorScheme cs, Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    switch (achievement) {
      case RatingAchievement.none:
        return cs.outline;
      case RatingAchievement.bronzeTrophy:
        return isDark ? const Color(0xFFD9915B) : const Color(0xFFA65E2E);
      case RatingAchievement.silverTrophy:
        return isDark ? const Color(0xFFCBD5E1) : const Color(0xFF64748B);
      case RatingAchievement.goldTrophy:
        return isDark ? const Color(0xFFFACC15) : const Color(0xFFC2820A);
      case RatingAchievement.crown:
        return isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (achievement == RatingAchievement.none) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    final color = _accentColor(theme.colorScheme, theme.brightness);

    final icon = SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _AchievementGlyphPainter(
          isCrown: achievement == RatingAchievement.crown,
          color: color,
        ),
      ),
    );

    if (!showLabel) return icon;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        border: Border.all(color: color.withValues(alpha: 0.45), width: 1),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          icon,
          const SizedBox(width: 4),
          Text(
            achievement.label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _AchievementGlyphPainter extends CustomPainter {
  const _AchievementGlyphPainter({
    required this.isCrown,
    required this.color,
  });

  final bool isCrown;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.105).clamp(1.2, 2.0)
      ..strokeJoin = StrokeJoin.miter
      ..strokeCap = StrokeCap.square;

    if (isCrown) {
      // Swiss angular 3-peak crown
      final path = Path()
        ..moveTo(w * 0.12, h * 0.78)
        ..lineTo(w * 0.16, h * 0.28)
        ..lineTo(w * 0.38, h * 0.52)
        ..lineTo(w * 0.50, h * 0.18)
        ..lineTo(w * 0.62, h * 0.52)
        ..lineTo(w * 0.84, h * 0.28)
        ..lineTo(w * 0.88, h * 0.78)
        ..close();
      canvas.drawPath(path, stroke);
      canvas.drawLine(
        Offset(w * 0.14, h * 0.88),
        Offset(w * 0.86, h * 0.88),
        stroke,
      );
    } else {
      // Minimalist geometric trophy
      final cup = Path()
        ..moveTo(w * 0.26, h * 0.16)
        ..lineTo(w * 0.74, h * 0.16)
        ..lineTo(w * 0.68, h * 0.52)
        ..quadraticBezierTo(w * 0.50, h * 0.66, w * 0.32, h * 0.52)
        ..close();
      canvas.drawPath(cup, stroke);
      // Handles
      final leftHandle = Path()
        ..moveTo(w * 0.26, h * 0.24)
        ..lineTo(w * 0.14, h * 0.24)
        ..lineTo(w * 0.16, h * 0.44)
        ..lineTo(w * 0.30, h * 0.44);
      final rightHandle = Path()
        ..moveTo(w * 0.74, h * 0.24)
        ..lineTo(w * 0.86, h * 0.24)
        ..lineTo(w * 0.84, h * 0.44)
        ..lineTo(w * 0.70, h * 0.44);
      canvas.drawPath(leftHandle, stroke);
      canvas.drawPath(rightHandle, stroke);
      // Stem & base
      canvas.drawLine(
        Offset(w * 0.50, h * 0.60),
        Offset(w * 0.50, h * 0.82),
        stroke,
      );
      canvas.drawLine(
        Offset(w * 0.28, h * 0.84),
        Offset(w * 0.72, h * 0.84),
        stroke,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _AchievementGlyphPainter oldDelegate) =>
      oldDelegate.isCrown != isCrown || oldDelegate.color != color;
}

/// Unified Swiss 2-column Hub stat bar:
/// Left: 累计对局 (total games played/won), Right: 排位分 + tier + thin achievement + reset trigger.
class HubRatingSummaryBar extends StatelessWidget {
  const HubRatingSummaryBar({
    super.key,
    required this.gameId,
    required this.gameTitle,
    required this.totalGames,
    this.totalGamesLabel = '累计对局',
    this.onResetCompleted,
  });

  final String gameId;
  final String gameTitle;
  final int totalGames;
  final String totalGamesLabel;
  final VoidCallback? onResetCompleted;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ValueListenableBuilder<int>(
      valueListenable: RatingService.instance.versionNotifier,
      builder: (context, _, _) {
        final gr = RatingService.instance.getRating(gameId);
        return Container(
          decoration: BoxDecoration(
            color: cs.surfaceContainerLowest,
            border: Border.all(color: cs.outlineVariant, width: 1),
            borderRadius: BorderRadius.circular(3),
          ),
          child: IntrinsicHeight(
            child: Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          totalGamesLabel,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$totalGames',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            color: cs.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                VerticalDivider(
                  width: 1,
                  thickness: 1,
                  color: cs.outlineVariant,
                ),
                Expanded(
                  flex: 2,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    '排位分',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: cs.onSurfaceVariant,
                                    ),
                                  ),
                                  if (gr.hasPlayed) ...[
                                    const SizedBox(width: 6),
                                    Text(
                                      gr.tier.label,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: cs.primary,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Text(
                                    gr.hasPlayed ? '${gr.rating}' : '未定级',
                                    style: TextStyle(
                                      fontSize: gr.hasPlayed ? 20 : 15,
                                      fontWeight: FontWeight.w800,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                      color: gr.hasPlayed
                                          ? cs.onSurface
                                          : cs.onSurfaceVariant,
                                    ),
                                  ),
                                  if (gr.achievement !=
                                      RatingAchievement.none) ...[
                                    const SizedBox(width: 8),
                                    RatingAchievementBadge(
                                      achievement: gr.achievement,
                                      size: 14,
                                      showLabel: true,
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                        if (gr.hasPlayed)
                          IconButton(
                            tooltip: '重置排位分',
                            visualDensity: VisualDensity.compact,
                            onPressed: () async {
                              final confirmed = await showResetRatingDialog(
                                context,
                                gameTitle: gameTitle,
                              );
                              if (!confirmed) return;
                              HapticService.medium();
                              await RatingService.instance.resetGame(gameId);
                              onResetCompleted?.call();
                            },
                            icon: Icon(
                              Icons.restart_alt_rounded,
                              size: 18,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Confirmation dialog before wiping a single game's Rating & Trophy/Crown.
Future<bool> showResetRatingDialog(
  BuildContext context, {
  required String gameTitle,
}) async {
  final cs = Theme.of(context).colorScheme;
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      title: Text(
        '重置「$gameTitle」排位分？',
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
      content: Text(
        '将清空该玩法的当前排位分、历史最高分与奖杯/皇冠徽章，恢复为未定级状态。其他游戏的排位与灵感点不受影响。',
        style: TextStyle(fontSize: 13.5, color: cs.onSurfaceVariant, height: 1.5),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('取消'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: cs.error,
            foregroundColor: cs.onError,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('确认重置'),
        ),
      ],
    ),
  );
  return result ?? false;
}
