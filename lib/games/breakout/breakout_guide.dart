import 'package:flutter/material.dart';

import '../../widgets/game_modals.dart';

/// Breakout 的统一 `?` 玩法与算法说明。
///
/// 由 Hub 与游玩页共用，避免两处内容漂移。
Future<void> showBreakoutGuideSheet(BuildContext context) {
  return showGameGuideSheet(
      context,
      code: '03 · BREAKOUT',
      title: '极简打砖块',
      subtitle: '全域滑动控板、削球伪物理与道具说明',
      gameplaySections: const [
        GuideSection(
          indexLabel: '01',
          title: '全域左右滑动（告别误触 Home 栏）',
          body: '整个游戏区域（含左右边缘）任意高度都可左右滑动控制挡板，无需贴着屏幕最底边操作，既不挡视野也不会误触全面屏手势。点按即可发球。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '滑块削球伪物理 + 落点控角',
          body: '撞击挡板左右两侧可打出尖锐斜角；接球瞬间横向滑动挡板，还会把滑动速度叠加进球的横移（削球变向），更容易把球打进微粒矩阵的走廊缺口！',
        ),
        GuideSection(
          indexLabel: '03',
          title: '三种道具（支持图标 / 字母切换）',
          body: '宽板（W / ◄►）：挡板加宽 10 秒；多球（M / ∴）：场上球分裂加倍（最多 8 球）；穿透（P / ▲）：6 秒内直线凿穿整排砖块不反弹！顶栏可随时切换图标或字母显示。',
        ),
      ],
      algorithmSubtitle: '120Hz 帧同步 + 4× 子步防穿模 + 速度叠加削球',
      algorithmSections: const [
        GuideSection(
          indexLabel: '01',
          title: '120Hz 原生 Ticker + 4× 子步物理',
          body: '绑定屏幕原生刷新率，每帧拆分为 4 个物理子步逐次积分检测，确保在 24×18 高密度微粒矩阵与高速球下绝不穿模或漏判。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '滑块速度滤波与伪物理削球',
          body: '引擎对挡板瞬时位移做一阶指数平滑滤波得到 paddleVx，碰撞时与相对落点 hitRel 按 0.85·hitRel + 0.22·paddleVx 融合映射至 [-67°, +67°]，兼顾高操控性与防死循环横飞。',
        ),
        GuideSection(
          indexLabel: '03',
          title: 'Circle-AABB 最近点法线反射',
          body: '将球心钳制到砖块矩形区间求最近点，比较 |dx| 与 |dy| 判定法线方向，配合微粒粒子池上限控制保持 120fps 恒定帧率。',
        ),
      ],
    );
}
