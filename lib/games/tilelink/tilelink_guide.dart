import 'package:flutter/material.dart';

import '../../widgets/game_modals.dart';

/// TileLink 的统一 `?` 玩法与算法说明。
///
/// 由 Hub 与游玩页共用，避免两处内容漂移。
Future<void> showTileLinkGuideSheet(BuildContext context) {
  return showGameGuideSheet(
      context,
      code: 'TILE LINK',
      title: '连连看',
      subtitle: '配对消除规则与模式说明',
      gameplaySections: const [
        GuideSection(
          indexLabel: '01',
          title: '核心规则',
          body: '依次点击两个相同的几何图案方块；只要它们之间能用一条不超过 2 次转弯（最多 3 段直线）且不经过其他方块的折线连通，即可消除。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '自动重排与限时奖励',
          body: '当场上没有可消除的配对时会自动洗牌重排；限时模式下，每成功连消一对都会补充 2 秒时间。',
        ),
      ],
      algorithmSubtitle: '外扩边界广度优先搜索（≤2 折弯路径）',
      algorithmSections: const [
        GuideSection(
          indexLabel: '01',
          title: '外扩 1 格边界 + 状态空间 BFS',
          body: '将棋盘外围补齐一圈虚拟空格，以 (行, 列, 当前方向) 为状态节点、转弯次数 ≤ 2 为剪枝条件做广度优先搜索，即可精确求出最短折弯连线并用于闪现动画。',
        ),
      ],
    );
}
