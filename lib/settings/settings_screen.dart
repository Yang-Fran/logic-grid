import 'package:flutter/material.dart';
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
  late String _minesMode;
  late bool _nonoAutoCross;
  late String _breakoutPowerStyle;

  @override
  void initState() {
    super.initState();
    _haptics = StorageService.instance.loadHapticsEnabled();
    _minesMode = StorageService.instance.loadMinesInputMode();
    _nonoAutoCross = StorageService.instance.loadNonogramAutoCross();
    _breakoutPowerStyle = StorageService.instance.loadBreakoutPowerStyle();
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
              _SectionTitle('APPEARANCE // 外观主题'),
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
              _SectionTitle('INTERACTION // 触感与默认交互'),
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
                      title: '扫雷默认反转模式',
                      subtitle: _minesMode == 'tapFlag'
                          ? '当前：点按标旗 · 长按开格'
                          : '当前：点按开格 · 长按标旗',
                      value: _minesMode == 'tapFlag',
                      onChanged: (v) {
                        HapticService.selection();
                        final next = v ? 'tapFlag' : 'tapReveal';
                        setState(() => _minesMode = next);
                        StorageService.instance.saveMinesInputMode(next);
                      },
                    ),
                    Divider(height: 1, color: cs.outlineVariant),
                    _SwitchRow(
                      title: '数织完成行/列自动补×',
                      subtitle: '满足提示数字后自动标记其余空格',
                      value: _nonoAutoCross,
                      onChanged: (v) {
                        HapticService.selection();
                        setState(() => _nonoAutoCross = v);
                        StorageService.instance.saveNonogramAutoCross(v);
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
              _SectionTitle('DATA // 灵感点与数据管理'),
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
                  'LOGIC GRID // 谜题集 · SWISS MINIMAL EDITION',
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
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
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
                      color: danger ? cs.error : cs.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: danger ? cs.error : cs.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
