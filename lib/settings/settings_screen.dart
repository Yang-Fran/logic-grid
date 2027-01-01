import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/calibration_service.dart';
import '../services/currency_service.dart';
import '../services/haptic_service.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.themeController});

  final ThemeController themeController;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late bool _haptics;
  late String _breakoutPowerStyle;
  late bool _calibrationEnabled;
  int _calibrationCount = 0;

  @override
  void initState() {
    super.initState();
    _haptics = StorageService.instance.loadHapticsEnabled();
    _breakoutPowerStyle = StorageService.instance.loadBreakoutPowerStyle();
    _calibrationEnabled = CalibrationService.instance.enabled;
    _calibrationCount = CalibrationService.instance.count;
  }

  /// 复制标定数据到剪贴板。
  Future<void> _exportCalibration() async {
    final json = CalibrationService.instance.exportJson();
    await Clipboard.setData(ClipboardData(text: json));
    if (!mounted) return;
    setState(() => _calibrationCount = CalibrationService.instance.count);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('已复制 $_calibrationCount 条标定数据到剪贴板'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _clearCalibration() async {
    await _confirmAction(
      title: '清空标定数据？',
      content: '将删除已采集的全部体感标注，此操作不可恢复。',
      onConfirm: () async {
        await CalibrationService.instance.clear();
        if (!mounted) return;
        setState(() => _calibrationCount = 0);
      },
    );
  }

  Future<void> _confirmAction({
    required String title,
    required String content,
    required Future<void> Function() onConfirm,
  }) async {
    final cs = Theme.of(context).colorScheme;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: cs.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
          side: BorderSide(color: cs.outlineVariant),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: cs.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                content,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: cs.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(false),
                    child: const Text('取消'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: cs.error,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    onPressed: () => Navigator.of(ctx).pop(true),
                    child: const Text('确认清除'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (ok == true) {
      await onConfirm();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('已清除'),
          duration: Duration(seconds: 1),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return AnimatedBuilder(
      animation: widget.themeController,
      builder: (context, _) {
        final ctrl = widget.themeController;
        return Scaffold(
          appBar: AppBar(
            titleSpacing: 0,
            title: const Text('设置'),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Divider(height: 1, thickness: 1, color: cs.outlineVariant),
            ),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              _SectionTitle('外观主题'),
              const SizedBox(height: 8),
              _SwissBox(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _ChoiceButton(
                              selected: !ctrl.isDark,
                              label: '浅色纸面',
                              onTap: () {
                                HapticService.selection();
                                ctrl.setThemeMode(ThemeMode.light);
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _ChoiceButton(
                              selected: ctrl.isDark,
                              label: '深色仪器',
                              onTap: () {
                                HapticService.selection();
                                ctrl.setThemeMode(ThemeMode.dark);
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          for (final accent in AppAccent.values) ...[
                            Expanded(
                              child: _AccentTile(
                                accent: accent,
                                isDark: ctrl.isDark,
                                selected: ctrl.accent == accent,
                                onTap: () {
                                  HapticService.selection();
                                  ctrl.setAccent(accent);
                                },
                              ),
                            ),
                            if (accent != AppAccent.values.last)
                              const SizedBox(width: 8),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 20),
              _SectionTitle('触感与交互'),
              const SizedBox(height: 8),
              _SwissBox(
                child: Column(
                  children: [
                    _SwitchRow(
                      title: '触感震动反馈',
                      subtitle: '点按、连涂、撞击与通关时的马达反馈',
                      value: _haptics,
                      onChanged: (v) {
                        setState(() => _haptics = v);
                        StorageService.instance.saveHapticsEnabled(v);
                        if (v) HapticService.selection();
                      },
                    ),
                    Divider(height: 1, color: cs.outlineVariant),
                    _SwitchRow(
                      title: '打砖块道具使用图标显示',
                      subtitle: _breakoutPowerStyle == 'icon'
                          ? '当前：几何图标（◄► / ∴ / ▲）'
                          : '当前：字母缩写（W / M / P）',
                      value: _breakoutPowerStyle == 'icon',
                      onChanged: (v) {
                        HapticService.selection();
                        final next = v ? 'icon' : 'letter';
                        setState(() => _breakoutPowerStyle = next);
                        StorageService.instance.saveBreakoutPowerStyle(next);
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),
              _SectionTitle('难度标定（开发用）'),
              const SizedBox(height: 8),
              _SwissBox(
                child: Column(
                  children: [
                    _SwitchRow(
                      title: '通关后询问体感难度',
                      subtitle: '仅用于校准难度评分，正式发布前关闭',
                      value: _calibrationEnabled,
                      onChanged: (v) async {
                        await CalibrationService.instance.setEnabled(v);
                        if (!mounted) return;
                        setState(() => _calibrationEnabled = v);
                      },
                    ),
                    Divider(height: 1, color: cs.outlineVariant),
                    _ActionRow(
                      title: '复制标定数据（已采集 $_calibrationCount 条）',
                      subtitle: _calibrationCount == 0
                          ? '通关数织后标注即可采集'
                          : '复制 JSON 到剪贴板，粘贴给开发者做权重拟合',
                      onTap: _calibrationCount == 0 ? null : _exportCalibration,
                    ),
                    Divider(height: 1, color: cs.outlineVariant),
                    _ActionRow(
                      title: '清空标定数据',
                      subtitle: '删除全部已采集的体感标注',
                      danger: true,
                      onTap: _calibrationCount == 0 ? null : _clearCalibration,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),
              _SectionTitle('灵感点与数据管理'),
              const SizedBox(height: 8),
              _SwissBox(
                child: Column(
                  children: [
                    ValueListenableBuilder<int>(
                      valueListenable: CurrencyService.instance.balanceNotifier,
                      builder: (context, balance, _) => Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '灵感点余额',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: cs.onSurface,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '通关自动获取，可用于换取卡关提示（撤销永久免费）',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: cs.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '◆ $balance',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                                color: cs.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Divider(height: 1, color: cs.outlineVariant),
                    _ActionRow(
                      title: '清除全部未完成残局',
                      subtitle: '仅移除断点续玩存档，保留历史最佳纪录',
                      onTap: () => _confirmAction(
                        title: '清除残局存档？',
                        content: '将删除所有游戏的未完成进度，历史最佳纪录不受影响。',
                        onConfirm: StorageService.instance.clearAllSaves,
                      ),
                    ),
                    Divider(height: 1, color: cs.outlineVariant),
                    _ActionRow(
                      title: '重置全部战绩与 PB 记录',
                      subtitle: '清空所有游戏的最佳用时、3BV/s、连胜与高分',
                      danger: true,
                      onTap: () => _confirmAction(
                        title: '重置全部记录？',
                        content: '此操作不可恢复，将清空所有游戏的历史最佳纪录和统计数据。',
                        onConfirm: StorageService.instance.clearAllRecords,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),
              Center(
                child: Text(
                  '谜题集 · Logic Grid',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 10.5,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.2,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
  }
}

class _SwissBox extends StatelessWidget {
  const _SwissBox({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerLowest,
        border: Border.all(color: cs.outlineVariant),
        borderRadius: BorderRadius.circular(4),
      ),
      child: child,
    );
  }
}

class _ChoiceButton extends StatelessWidget {
  const _ChoiceButton({
    required this.selected,
    required this.label,
    required this.onTap,
  });

  final bool selected;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? cs.primary.withValues(alpha: 0.12)
              : cs.surfaceContainerLow,
          border: Border.all(
            color: selected ? cs.primary : cs.outlineVariant,
            width: selected ? 1.5 : 1,
          ),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: selected ? cs.primary : cs.onSurface,
          ),
        ),
      ),
    );
  }
}

class _AccentTile extends StatelessWidget {
  const _AccentTile({
    required this.accent,
    required this.isDark,
    required this.selected,
    required this.onTap,
  });

  final AppAccent accent;
  final bool isDark;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final swatch = isDark ? accent.darkSeed : accent.lightSeed;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: selected
              ? swatch.withValues(alpha: 0.12)
              : cs.surfaceContainerLow,
          border: Border.all(
            color: selected ? swatch : cs.outlineVariant,
            width: selected ? 1.5 : 1,
          ),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Column(
          children: [
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                color: swatch,
                borderRadius: BorderRadius.circular(2),
              ),
              child: selected
                  ? const Icon(Icons.check_rounded,
                      size: 13, color: Colors.white)
                  : null,
            ),
            const SizedBox(height: 5),
            Text(
              accent.label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: cs.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SwitchListTile(
      value: value,
      onChanged: onChanged,
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: cs.onSurface,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.danger = false,
  });

  final String title;
  final String subtitle;

  /// 为 null 时呈禁用态（用于「无数据时不可导出」这类场景）。
  final VoidCallback? onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final enabled = onTap != null;
    final titleColor = !enabled
        ? cs.onSurfaceVariant.withValues(alpha: 0.5)
        : danger
            ? cs.error
            : cs.onSurface;
    final subColor = enabled
        ? cs.onSurfaceVariant
        : cs.onSurfaceVariant.withValues(alpha: 0.5);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: titleColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 11.5, color: subColor),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: !enabled
                  ? cs.onSurfaceVariant.withValues(alpha: 0.35)
                  : danger
                      ? cs.error
                      : cs.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
