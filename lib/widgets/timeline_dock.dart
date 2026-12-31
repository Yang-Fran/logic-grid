import 'package:flutter/material.dart';
import '../services/haptic_service.dart';

/// Swiss minimalist bottom timeline control bar for deep-iteration puzzles:
/// [撤销] [重做] [打点 (DFS 节点)] [回退节点] + optional game-specific trailing slot.
///
/// Undo, redo, and DFS checkpoints are always free and never consume Inspiration Points.
class TimelineDock extends StatelessWidget {
  const TimelineDock({
    super.key,
    required this.canUndo,
    required this.canRedo,
    required this.isCurrentMarked,
    required this.checkpointCount,
    required this.canRevertToCheckpoint,
    required this.onUndo,
    required this.onRedo,
    required this.onToggleCheckpoint,
    required this.onRevertToCheckpoint,
    this.onClearCheckpoints,
    this.trailing,
  });

  final bool canUndo;
  final bool canRedo;
  final bool isCurrentMarked;
  final int checkpointCount;
  final bool canRevertToCheckpoint;
  final VoidCallback onUndo;
  final VoidCallback onRedo;
  final VoidCallback onToggleCheckpoint;
  final VoidCallback onRevertToCheckpoint;
  final VoidCallback? onClearCheckpoints;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerLowest,
        border: Border(
          top: BorderSide(color: cs.outlineVariant, width: 1),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Row(
            children: [
              _DockButton(
                icon: Icons.undo_rounded,
                label: '撤销',
                enabled: canUndo,
                onTap: () {
                  HapticService.light();
                  onUndo();
                },
              ),
              const SizedBox(width: 6),
              _DockButton(
                icon: Icons.redo_rounded,
                label: '重做',
                enabled: canRedo,
                onTap: () {
                  HapticService.light();
                  onRedo();
                },
              ),
              const SizedBox(width: 6),
              _DockButton(
                icon: isCurrentMarked
                    ? Icons.flag_rounded
                    : Icons.outlined_flag_rounded,
                label: checkpointCount > 0 ? '节点 $checkpointCount' : '打点',
                enabled: true,
                highlighted: isCurrentMarked,
                onTap: () {
                  HapticService.selection();
                  onToggleCheckpoint();
                },
                onLongPress: checkpointCount > 0 && onClearCheckpoints != null
                    ? () {
                        HapticService.medium();
                        onClearCheckpoints!();
                      }
                    : null,
              ),
              const SizedBox(width: 6),
              _DockButton(
                icon: Icons.history_rounded,
                label: '回退',
                enabled: canRevertToCheckpoint,
                onTap: () {
                  HapticService.medium();
                  onRevertToCheckpoint();
                },
              ),
              if (trailing != null) ...[
                const SizedBox(width: 8),
                trailing!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DockButton extends StatelessWidget {
  const _DockButton({
    required this.icon,
    required this.label,
    required this.enabled,
    required this.onTap,
    this.onLongPress,
    this.highlighted = false,
  });

  final IconData icon;
  final String label;
  final bool enabled;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bg = highlighted
        ? cs.primary.withValues(alpha: 0.14)
        : cs.surfaceContainerLow;
    final border = highlighted ? cs.primary : cs.outlineVariant;
    final fg = !enabled
        ? cs.onSurfaceVariant.withValues(alpha: 0.35)
        : (highlighted ? cs.primary : cs.onSurface);

    return Expanded(
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(3),
          side: BorderSide(color: border, width: 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(3),
          onTap: enabled ? onTap : null,
          onLongPress: enabled ? onLongPress : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 16, color: fg),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: fg,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
