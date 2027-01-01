import 'package:flutter/material.dart';

import '../../widgets/game_modals.dart';

/// Untangle 的统一 `?` 玩法与算法说明。
///
/// 由 Hub 与游玩页共用，避免两处内容漂移。
Future<void> showUntangleGuideSheet(BuildContext context) {
  return showGameGuideSheet(
      context,
      code: '05 · UNTANGLE',
      title: '解线结',
      subtitle: '自由拖拽节点、实时交叉检测与理顺思路',
      gameplaySections: const [
        GuideSection(
          indexLabel: '01',
          title: '核心规则',
          body: '自由拖动任意圆点节点的位置，直到所有连线之间不再有任何交叉（顶部 CROSS 归零）即通关。每一题都保证存在无交叉平面解。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '交互细节',
          body: '存在交叉的线段实时标红，已理顺的线段呈清爽墨色；按住拖动某个节点时，与它相连的所有边都会加粗高亮，方便你瞬间看清它应该拉到哪一侧。',
        ),
        GuideSection(
          indexLabel: '03',
          title: '推荐解题思路',
          body: '先找出连线最少（度为 2 或 3）的节点拉到外围，再把连接最多的“核心枢纽点”放到中央，或者先拉开外圈大三角形骨架再逐个安放内部节点。',
        ),
      ],
      algorithmSubtitle: '平面贪心三角剖分生成 + 向量叉积 O(E²) 实时交叉检测',
      algorithmSections: const [
        GuideSection(
          indexLabel: '01',
          title: '如何 100% 保证图是可解的平面图？',
          body: '生成器先在平面内采样 N 个间距均匀的“答案坐标”，按欧氏距离从短到长贪心加入不与已有边相交的线段（构成极大平面子图），最后把全部节点打乱排列到圆周上作为开局。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '120Hz 实时二维向量叉积相交检测',
          body: '拖动节点时每一帧对所有不共端点的边对执行跨立实验（比较向量叉积符号），在 N ≤ 30 时仅需微秒级运算即可实时刷新每条线的交叉状态。',
        ),
      ],
    );
}
