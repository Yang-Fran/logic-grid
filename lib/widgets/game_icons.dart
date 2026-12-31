import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Swiss geometric emblem for the App Logo.
class AppLogoMark extends StatelessWidget {
  const AppLogoMark({super.key, this.size = 28});

  final double size;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return CustomPaint(
      size: Size.square(size),
      painter: _AppLogoPainter(
        ink: cs.onSurface,
        accent: cs.primary,
        muted: cs.outlineVariant,
      ),
    );
  }
}

class _AppLogoPainter extends CustomPainter {
  _AppLogoPainter({
    required this.ink,
    required this.accent,
    required this.muted,
  });

  final Color ink;
  final Color accent;
  final Color muted;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final cell = s / 3;
    final gap = s * 0.06;

    final inkPaint = Paint()..color = ink;
    final accentPaint = Paint()..color = accent;
    final borderPaint = Paint()
      ..color = muted
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    // 3x3 Swiss logic pattern
    const pattern = [
      [1, 1, 0],
      [1, 2, 1],
      [0, 1, 1],
    ];

    for (var r = 0; r < 3; r++) {
      for (var c = 0; c < 3; c++) {
        final rect = Rect.fromLTWH(
          c * cell + gap / 2,
          r * cell + gap / 2,
          cell - gap,
          cell - gap,
        );
        final v = pattern[r][c];
        if (v == 2) {
          canvas.drawRect(rect, accentPaint);
        } else if (v == 1) {
          canvas.drawRect(rect, inkPaint);
        } else {
          canvas.drawRect(rect, borderPaint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _AppLogoPainter oldDelegate) =>
      ink != oldDelegate.ink || accent != oldDelegate.accent;
}

/// Minimalist Swiss architectural emblem for Minesweeper.
class MinesweeperEmblem extends StatelessWidget {
  const MinesweeperEmblem({super.key, this.size = 44});

  final double size;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return CustomPaint(
      size: Size.square(size),
      painter: _MinesweeperEmblemPainter(
        ink: cs.onSurface,
        accent: cs.primary,
        muted: cs.outlineVariant,
        fillMuted: cs.surfaceContainer,
      ),
    );
  }
}

class _MinesweeperEmblemPainter extends CustomPainter {
  _MinesweeperEmblemPainter({
    required this.ink,
    required this.accent,
    required this.muted,
    required this.fillMuted,
  });

  final Color ink;
  final Color accent;
  final Color muted;
  final Color fillMuted;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final cell = s / 3;
    final gridPaint = Paint()
      ..color = muted
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    final hiddenPaint = Paint()..color = fillMuted;
    final accentPaint = Paint()..color = accent;

    // Outer frame
    canvas.drawRect(Rect.fromLTWH(0.6, 0.6, s - 1.2, s - 1.2), gridPaint);

    // Some unrevealed cells
    canvas.drawRect(Rect.fromLTWH(1, 1, cell - 1, cell - 1), hiddenPaint);
    canvas.drawRect(
      Rect.fromLTWH(cell * 2, cell * 2, cell - 1, cell - 1),
      hiddenPaint,
    );

    // Gridlines
    for (var i = 1; i < 3; i++) {
      canvas.drawLine(Offset(i * cell, 0), Offset(i * cell, s), gridPaint);
      canvas.drawLine(Offset(0, i * cell), Offset(s, i * cell), gridPaint);
    }

    // Center bold Swiss flag triangle
    final cx = cell * 1.5;
    final cy = cell * 1.5;
    final poleX = cx - cell * 0.14;
    final top = cy - cell * 0.3;
    final bottom = cy + cell * 0.3;
    canvas.drawLine(
      Offset(poleX, top),
      Offset(poleX, bottom),
      Paint()
        ..color = ink
        ..strokeWidth = 1.6,
    );
    final flag = Path()
      ..moveTo(poleX, top)
      ..lineTo(poleX + cell * 0.42, top + cell * 0.18)
      ..lineTo(poleX, top + cell * 0.36)
      ..close();
    canvas.drawPath(flag, accentPaint);

    // Crisp dot in top-right cell
    canvas.drawCircle(
      Offset(cell * 2.5, cell * 0.5),
      cell * 0.14,
      Paint()..color = ink,
    );
  }

  @override
  bool shouldRepaint(covariant _MinesweeperEmblemPainter oldDelegate) =>
      ink != oldDelegate.ink || accent != oldDelegate.accent;
}

/// Minimalist Swiss architectural emblem for Nonogram.
class NonogramEmblem extends StatelessWidget {
  const NonogramEmblem({super.key, this.size = 44});

  final double size;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return CustomPaint(
      size: Size.square(size),
      painter: _NonogramEmblemPainter(
        ink: cs.onSurface,
        accent: cs.primary,
        muted: cs.outlineVariant,
      ),
    );
  }
}

class _NonogramEmblemPainter extends CustomPainter {
  _NonogramEmblemPainter({
    required this.ink,
    required this.accent,
    required this.muted,
  });

  final Color ink;
  final Color accent;
  final Color muted;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final cell = s / 4;

    final gridPaint = Paint()
      ..color = muted
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    final accentPaint = Paint()..color = accent;
    final crossPaint = Paint()
      ..color = ink.withValues(alpha: 0.45)
      ..strokeWidth = 1.2;

    canvas.drawRect(Rect.fromLTWH(0.6, 0.6, s - 1.2, s - 1.2), gridPaint);

    // 1 = filled, 2 = cross
    const cells = [
      [1, 1, 2, 0],
      [1, 2, 1, 1],
      [2, 1, 1, 0],
      [0, 1, 2, 1],
    ];

    for (var r = 0; r < 4; r++) {
      for (var c = 0; c < 4; c++) {
        final rect = Rect.fromLTWH(c * cell, r * cell, cell, cell);
        if (cells[r][c] == 1) {
          canvas.drawRect(rect.deflate(1.6), accentPaint);
        } else if (cells[r][c] == 2) {
          final p = cell * 0.28;
          canvas.drawLine(
            Offset(rect.left + p, rect.top + p),
            Offset(rect.right - p, rect.bottom - p),
            crossPaint,
          );
          canvas.drawLine(
            Offset(rect.right - p, rect.top + p),
            Offset(rect.left + p, rect.bottom - p),
            crossPaint,
          );
        }
      }
    }

    for (var i = 1; i < 4; i++) {
      canvas.drawLine(Offset(i * cell, 0), Offset(i * cell, s), gridPaint);
      canvas.drawLine(Offset(0, i * cell), Offset(s, i * cell), gridPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _NonogramEmblemPainter oldDelegate) =>
      ink != oldDelegate.ink || accent != oldDelegate.accent;
}

/// Minimalist Swiss architectural emblem for Breakout.
class BreakoutEmblem extends StatelessWidget {
  const BreakoutEmblem({super.key, this.size = 44});

  final double size;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return CustomPaint(
      size: Size.square(size),
      painter: _BreakoutEmblemPainter(
        ink: cs.onSurface,
        accent: cs.primary,
        muted: cs.outlineVariant,
      ),
    );
  }
}

class _BreakoutEmblemPainter extends CustomPainter {
  _BreakoutEmblemPainter({
    required this.ink,
    required this.accent,
    required this.muted,
  });

  final Color ink;
  final Color accent;
  final Color muted;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final framePaint = Paint()
      ..color = muted
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawRect(Rect.fromLTWH(0.6, 0.6, s - 1.2, s - 1.2), framePaint);

    final brickW = (s - 10) / 3;
    final brickH = s * 0.13;
    final inkPaint = Paint()..color = ink;
    final accentPaint = Paint()..color = accent;

    // 2 rows of crisp bricks
    for (var r = 0; r < 2; r++) {
      for (var c = 0; c < 3; c++) {
        if (r == 1 && c == 1) continue; // broken gap
        final rect = Rect.fromLTWH(
          4 + c * (brickW + 1),
          5 + r * (brickH + 2.5),
          brickW - 1,
          brickH,
        );
        canvas.drawRect(rect, (r == 0 && c == 1) ? accentPaint : inkPaint);
      }
    }

    // Ball in flight
    canvas.drawCircle(Offset(s * 0.56, s * 0.58), s * 0.08, accentPaint);

    // Paddle at bottom
    canvas.drawRect(
      Rect.fromLTWH(s * 0.24, s * 0.80, s * 0.52, s * 0.09),
      inkPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _BreakoutEmblemPainter oldDelegate) =>
      ink != oldDelegate.ink || accent != oldDelegate.accent;
}

/// Minimalist Swiss emblem for Slitherlink (closed geometric loop).
class SlitherlinkEmblem extends StatelessWidget {
  const SlitherlinkEmblem({super.key, this.size = 44});

  final double size;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return CustomPaint(
      size: Size.square(size),
      painter: _SlitherlinkEmblemPainter(
        ink: cs.onSurface,
        accent: cs.primary,
        muted: cs.outlineVariant,
      ),
    );
  }
}

class _SlitherlinkEmblemPainter extends CustomPainter {
  _SlitherlinkEmblemPainter({
    required this.ink,
    required this.accent,
    required this.muted,
  });

  final Color ink;
  final Color accent;
  final Color muted;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    canvas.drawRect(
      Rect.fromLTWH(0.6, 0.6, s - 1.2, s - 1.2),
      Paint()
        ..color = muted
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    final step = s / 4;
    final dotPaint = Paint()..color = muted;
    for (var r = 1; r <= 3; r++) {
      for (var c = 1; c <= 3; c++) {
        canvas.drawCircle(Offset(c * step, r * step), 1.6, dotPaint);
      }
    }

    // Crisp geometric loop
    final loop = Path()
      ..moveTo(step, step)
      ..lineTo(step * 3, step)
      ..lineTo(step * 3, step * 2)
      ..lineTo(step * 2, step * 2)
      ..lineTo(step * 2, step * 3)
      ..lineTo(step, step * 3)
      ..close();
    canvas.drawPath(
      loop,
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeJoin = StrokeJoin.miter,
    );
  }

  @override
  bool shouldRepaint(covariant _SlitherlinkEmblemPainter oldDelegate) =>
      ink != oldDelegate.ink || accent != oldDelegate.accent;
}

/// Minimalist Swiss emblem for Untangle (planar graph nodes & edges).
class UntangleEmblem extends StatelessWidget {
  const UntangleEmblem({super.key, this.size = 44});

  final double size;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return CustomPaint(
      size: Size.square(size),
      painter: _UntangleEmblemPainter(
        ink: cs.onSurface,
        accent: cs.primary,
        muted: cs.outlineVariant,
      ),
    );
  }
}

class _UntangleEmblemPainter extends CustomPainter {
  _UntangleEmblemPainter({
    required this.ink,
    required this.accent,
    required this.muted,
  });

  final Color ink;
  final Color accent;
  final Color muted;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    canvas.drawRect(
      Rect.fromLTWH(0.6, 0.6, s - 1.2, s - 1.2),
      Paint()
        ..color = muted
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    final pts = [
      Offset(s * 0.24, s * 0.26),
      Offset(s * 0.76, s * 0.24),
      Offset(s * 0.50, s * 0.52),
      Offset(s * 0.26, s * 0.78),
      Offset(s * 0.78, s * 0.74),
    ];

    final edgePaint = Paint()
      ..color = ink.withValues(alpha: 0.55)
      ..strokeWidth = 1.4;
    const edges = [
      (0, 1),
      (0, 2),
      (1, 2),
      (0, 3),
      (2, 3),
      (2, 4),
      (1, 4),
      (3, 4),
    ];
    for (final (a, b) in edges) {
      canvas.drawLine(pts[a], pts[b], edgePaint);
    }

    for (var i = 0; i < pts.length; i++) {
      canvas.drawCircle(
        pts[i],
        i == 2 ? 3.8 : 3.0,
        Paint()..color = i == 2 ? accent : ink,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _UntangleEmblemPainter oldDelegate) =>
      ink != oldDelegate.ink || accent != oldDelegate.accent;
}

/// Swiss emblem for Snake.
class SnakeEmblem extends StatelessWidget {
  const SnakeEmblem({super.key, this.size = 44});

  final double size;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return CustomPaint(
      size: Size.square(size),
      painter: _SnakeEmblemPainter(
        ink: cs.onSurface,
        accent: cs.primary,
        muted: cs.outlineVariant,
      ),
    );
  }
}

class _SnakeEmblemPainter extends CustomPainter {
  _SnakeEmblemPainter({
    required this.ink,
    required this.accent,
    required this.muted,
  });

  final Color ink;
  final Color accent;
  final Color muted;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    canvas.drawRect(
      Rect.fromLTWH(0.6, 0.6, s - 1.2, s - 1.2),
      Paint()
        ..color = muted
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    final cell = (s - 8) / 5;
    const body = [(3, 1), (3, 2), (2, 2), (2, 3), (1, 3)];
    final inkPaint = Paint()..color = ink;
    for (var i = 0; i < body.length; i++) {
      final (r, c) = body[i];
      canvas.drawRect(
        Rect.fromLTWH(4 + c * cell + 0.8, 4 + r * cell + 0.8, cell - 1.6, cell - 1.6),
        i == body.length - 1 ? (Paint()..color = accent) : inkPaint,
      );
    }
    // Food dot
    canvas.drawCircle(
      Offset(4 + 1.5 * cell, 4 + 1.5 * cell),
      cell * 0.34,
      Paint()..color = accent,
    );
  }

  @override
  bool shouldRepaint(covariant _SnakeEmblemPainter oldDelegate) =>
      ink != oldDelegate.ink || accent != oldDelegate.accent;
}

/// Swiss emblem for SameGame / Tile Blast.
class SameGameEmblem extends StatelessWidget {
  const SameGameEmblem({super.key, this.size = 44});

  final double size;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return CustomPaint(
      size: Size.square(size),
      painter: _SameGameEmblemPainter(
        ink: cs.onSurface,
        accent: cs.primary,
        muted: cs.outlineVariant,
      ),
    );
  }
}

class _SameGameEmblemPainter extends CustomPainter {
  _SameGameEmblemPainter({
    required this.ink,
    required this.accent,
    required this.muted,
  });

  final Color ink;
  final Color accent;
  final Color muted;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    canvas.drawRect(
      Rect.fromLTWH(0.6, 0.6, s - 1.2, s - 1.2),
      Paint()
        ..color = muted
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    final cell = (s - 8) / 3;
    final colors = [
      accent,
      ink.withValues(alpha: 0.72),
      muted,
    ];
    const grid = [
      [0, 0, 1],
      [2, 0, 1],
      [2, 2, 1],
    ];
    for (var r = 0; r < 3; r++) {
      for (var c = 0; c < 3; c++) {
        canvas.drawRect(
          Rect.fromLTWH(
            4 + c * cell + 1,
            4 + r * cell + 1,
            cell - 2,
            cell - 2,
          ),
          Paint()..color = colors[grid[r][c]],
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SameGameEmblemPainter oldDelegate) =>
      ink != oldDelegate.ink || accent != oldDelegate.accent;
}

/// Swiss emblem for Tile Link (Lianliankan).
class TileLinkEmblem extends StatelessWidget {
  const TileLinkEmblem({super.key, this.size = 44});

  final double size;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return CustomPaint(
      size: Size.square(size),
      painter: _TileLinkEmblemPainter(
        ink: cs.onSurface,
        accent: cs.primary,
        muted: cs.outlineVariant,
      ),
    );
  }
}

class _TileLinkEmblemPainter extends CustomPainter {
  _TileLinkEmblemPainter({
    required this.ink,
    required this.accent,
    required this.muted,
  });

  final Color ink;
  final Color accent;
  final Color muted;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    canvas.drawRect(
      Rect.fromLTWH(0.6, 0.6, s - 1.2, s - 1.2),
      Paint()
        ..color = muted
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // Connecting elbow path
    final p1 = Offset(s * 0.28, s * 0.30);
    final p2 = Offset(s * 0.72, s * 0.70);
    final path = Path()
      ..moveTo(p1.dx, p1.dy)
      ..lineTo(p2.dx, p1.dy)
      ..lineTo(p2.dx, p2.dy);
    canvas.drawPath(
      path,
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // Two matching geometric tiles
    canvas.drawRect(
      Rect.fromCenter(center: p1, width: s * 0.24, height: s * 0.24),
      Paint()..color = ink,
    );
    canvas.drawRect(
      Rect.fromCenter(center: p2, width: s * 0.24, height: s * 0.24),
      Paint()..color = ink,
    );
  }

  @override
  bool shouldRepaint(covariant _TileLinkEmblemPainter oldDelegate) =>
      ink != oldDelegate.ink || accent != oldDelegate.accent;
}

/// Swiss emblem for Net (Pipe Rotation / Plumber).
class NetEmblem extends StatelessWidget {
  const NetEmblem({super.key, this.size = 44});

  final double size;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return CustomPaint(
      size: Size.square(size),
      painter: _NetEmblemPainter(
        ink: cs.onSurface,
        accent: cs.primary,
        muted: cs.outlineVariant,
      ),
    );
  }
}

class _NetEmblemPainter extends CustomPainter {
  _NetEmblemPainter({
    required this.ink,
    required this.accent,
    required this.muted,
  });

  final Color ink;
  final Color accent;
  final Color muted;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    canvas.drawRect(
      Rect.fromLTWH(0.6, 0.6, s - 1.2, s - 1.2),
      Paint()
        ..color = muted
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    final c = s / 2;
    final pipe = Paint()
      ..color = accent
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.square;
    canvas.drawLine(Offset(c, s * 0.18), Offset(c, s * 0.82), pipe);
    canvas.drawLine(Offset(s * 0.18, c), Offset(s * 0.82, c), pipe);
    canvas.drawRect(
      Rect.fromCenter(center: Offset(c, c), width: s * 0.24, height: s * 0.24),
      Paint()..color = ink,
    );
    for (final pt in [
      Offset(c, s * 0.18),
      Offset(s * 0.82, c),
      Offset(c, s * 0.82),
      Offset(s * 0.18, c),
    ]) {
      canvas.drawCircle(pt, 3.0, Paint()..color = accent);
    }
  }

  @override
  bool shouldRepaint(covariant _NetEmblemPainter oldDelegate) =>
      ink != oldDelegate.ink || accent != oldDelegate.accent;
}

/// Swiss emblem for Water Sort.
class WaterSortEmblem extends StatelessWidget {
  const WaterSortEmblem({super.key, this.size = 44});

  final double size;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return CustomPaint(
      size: Size.square(size),
      painter: _WaterSortEmblemPainter(
        ink: cs.onSurface,
        accent: cs.primary,
        muted: cs.outlineVariant,
      ),
    );
  }
}

class _WaterSortEmblemPainter extends CustomPainter {
  _WaterSortEmblemPainter({
    required this.ink,
    required this.accent,
    required this.muted,
  });

  final Color ink;
  final Color accent;
  final Color muted;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    canvas.drawRect(
      Rect.fromLTWH(0.6, 0.6, s - 1.2, s - 1.2),
      Paint()
        ..color = muted
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    final tubeW = s * 0.22;
    final tubeH = s * 0.62;
    final top = s * 0.20;
    final stroke = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    // Left tube (accent + ink layers)
    final lx = s * 0.22;
    canvas.drawRect(
      Rect.fromLTWH(lx + 1, top + tubeH * 0.55, tubeW - 2, tubeH * 0.44),
      Paint()..color = ink.withValues(alpha: 0.7),
    );
    canvas.drawRect(
      Rect.fromLTWH(lx + 1, top + tubeH * 0.2, tubeW - 2, tubeH * 0.35),
      Paint()..color = accent,
    );
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTWH(lx, top, tubeW, tubeH),
        bottomLeft: const Radius.circular(5),
        bottomRight: const Radius.circular(5),
      ),
      stroke,
    );

    // Right tube (accent layer)
    final rx = s * 0.56;
    canvas.drawRect(
      Rect.fromLTWH(rx + 1, top + tubeH * 0.45, tubeW - 2, tubeH * 0.54),
      Paint()..color = accent,
    );
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTWH(rx, top, tubeW, tubeH),
        bottomLeft: const Radius.circular(5),
        bottomRight: const Radius.circular(5),
      ),
      stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _WaterSortEmblemPainter oldDelegate) =>
      ink != oldDelegate.ink || accent != oldDelegate.accent;
}

/// Swiss emblem for Hex Link (Honeycomb).
class HexLinkEmblem extends StatelessWidget {
  const HexLinkEmblem({super.key, this.size = 44});

  final double size;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return CustomPaint(
      size: Size.square(size),
      painter: _HexLinkEmblemPainter(
        ink: cs.onSurface,
        accent: cs.primary,
        muted: cs.outlineVariant,
      ),
    );
  }
}

class _HexLinkEmblemPainter extends CustomPainter {
  _HexLinkEmblemPainter({
    required this.ink,
    required this.accent,
    required this.muted,
  });

  final Color ink;
  final Color accent;
  final Color muted;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    canvas.drawRect(
      Rect.fromLTWH(0.6, 0.6, s - 1.2, s - 1.2),
      Paint()
        ..color = muted
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    Path hexAt(double cx, double cy, double r) {
      final path = Path();
      for (var i = 0; i < 6; i++) {
        final angle = (60 * i - 30) * math.pi / 180;
        final x = cx + r * math.cos(angle);
        final y = cy + r * math.sin(angle);
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      return path..close();
    }

    final r = s * 0.16;
    final stroke = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;

    canvas.drawPath(hexAt(s * 0.36, s * 0.34, r), Paint()..color = accent);
    canvas.drawPath(hexAt(s * 0.64, s * 0.34, r), stroke);
    canvas.drawPath(hexAt(s * 0.50, s * 0.62, r), Paint()..color = ink);
  }

  @override
  bool shouldRepaint(covariant _HexLinkEmblemPainter oldDelegate) =>
      ink != oldDelegate.ink || accent != oldDelegate.accent;
}

/// Swiss emblem for Schulte Grid (focus speed grid).
class SchulteEmblem extends StatelessWidget {
  const SchulteEmblem({super.key, this.size = 44});
  final double size;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return CustomPaint(
      size: Size.square(size),
      painter: _SimpleGridEmblemPainter(
        ink: cs.onSurface,
        accent: cs.primary,
        muted: cs.outlineVariant,
        kind: 0,
      ),
    );
  }
}

/// Swiss emblem for Numberlink / Flow.
class NumberlinkEmblem extends StatelessWidget {
  const NumberlinkEmblem({super.key, this.size = 44});
  final double size;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return CustomPaint(
      size: Size.square(size),
      painter: _SimpleGridEmblemPainter(
        ink: cs.onSurface,
        accent: cs.primary,
        muted: cs.outlineVariant,
        kind: 1,
      ),
    );
  }
}

/// Swiss emblem for Polyomino Packing.
class PolyominoEmblem extends StatelessWidget {
  const PolyominoEmblem({super.key, this.size = 44});
  final double size;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return CustomPaint(
      size: Size.square(size),
      painter: _SimpleGridEmblemPainter(
        ink: cs.onSurface,
        accent: cs.primary,
        muted: cs.outlineVariant,
        kind: 2,
      ),
    );
  }
}

/// Swiss emblem for Binairo / Unruly.
class BinairoEmblem extends StatelessWidget {
  const BinairoEmblem({super.key, this.size = 44});
  final double size;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return CustomPaint(
      size: Size.square(size),
      painter: _SimpleGridEmblemPainter(
        ink: cs.onSurface,
        accent: cs.primary,
        muted: cs.outlineVariant,
        kind: 3,
      ),
    );
  }
}

/// Swiss emblem for Sudoku.
class SudokuEmblem extends StatelessWidget {
  const SudokuEmblem({super.key, this.size = 44});
  final double size;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return CustomPaint(
      size: Size.square(size),
      painter: _SimpleGridEmblemPainter(
        ink: cs.onSurface,
        accent: cs.primary,
        muted: cs.outlineVariant,
        kind: 4,
      ),
    );
  }
}

/// Swiss emblem for Fifteen (Sliding Puzzle).
class FifteenEmblem extends StatelessWidget {
  const FifteenEmblem({super.key, this.size = 44});
  final double size;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return CustomPaint(
      size: Size.square(size),
      painter: _SimpleGridEmblemPainter(
        ink: cs.onSurface,
        accent: cs.primary,
        muted: cs.outlineVariant,
        kind: 5,
      ),
    );
  }
}

/// Swiss emblem for Loopover (Torus Slider).
class LoopoverEmblem extends StatelessWidget {
  const LoopoverEmblem({super.key, this.size = 44});
  final double size;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return CustomPaint(
      size: Size.square(size),
      painter: _SimpleGridEmblemPainter(
        ink: cs.onSurface,
        accent: cs.primary,
        muted: cs.outlineVariant,
        kind: 6,
      ),
    );
  }
}

class _SimpleGridEmblemPainter extends CustomPainter {
  _SimpleGridEmblemPainter({
    required this.ink,
    required this.accent,
    required this.muted,
    required this.kind,
  });

  final Color ink;
  final Color accent;
  final Color muted;
  final int kind;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    canvas.drawRect(
      Rect.fromLTWH(0.6, 0.6, s - 1.2, s - 1.2),
      Paint()
        ..color = muted
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    final gridP = Paint()
      ..color = muted
      ..strokeWidth = 1.0;

    switch (kind) {
      case 0: // Schulte: 3x3 grid + center accent crosshair
        final step = s / 3;
        for (var i = 1; i < 3; i++) {
          canvas.drawLine(Offset(i * step, 1), Offset(i * step, s - 1), gridP);
          canvas.drawLine(Offset(1, i * step), Offset(s - 1, i * step), gridP);
        }
        canvas.drawRect(
          Rect.fromLTWH(step + 2.5, step + 2.5, step - 5, step - 5),
          Paint()..color = accent,
        );
        canvas.drawCircle(Offset(step * 0.5, step * 0.5), 2.2, Paint()..color = ink);
        canvas.drawCircle(Offset(step * 2.5, step * 2.5), 2.2, Paint()..color = ink);

      case 1: // Numberlink: two non-crossing orthogonal pipes with dots
        final p1 = Path()
          ..moveTo(s * 0.24, s * 0.26)
          ..lineTo(s * 0.24, s * 0.74)
          ..lineTo(s * 0.74, s * 0.74);
        canvas.drawPath(
          p1,
          Paint()
            ..color = accent
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.0
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
        final p2 = Path()
          ..moveTo(s * 0.50, s * 0.26)
          ..lineTo(s * 0.74, s * 0.26)
          ..lineTo(s * 0.74, s * 0.50);
        canvas.drawPath(
          p2,
          Paint()
            ..color = ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.6
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
        for (final pt in [Offset(s * 0.24, s * 0.26), Offset(s * 0.74, s * 0.74)]) {
          canvas.drawCircle(pt, 3.6, Paint()..color = accent);
        }
        for (final pt in [Offset(s * 0.50, s * 0.26), Offset(s * 0.74, s * 0.50)]) {
          canvas.drawCircle(pt, 3.2, Paint()..color = ink);
        }

      case 2: // Polyomino: interlocking L-piece & T-piece
        final u = (s - 10) / 3;
        const o = 5.0;
        final accentP = Paint()..color = accent;
        final inkP = Paint()..color = ink;
        for (final cell in const [(0, 0), (1, 0), (2, 0), (2, 1)]) {
          canvas.drawRect(
            Rect.fromLTWH(o + cell.$2 * u + 1, o + cell.$1 * u + 1, u - 2, u - 2),
            accentP,
          );
        }
        for (final cell in const [(0, 1), (0, 2), (1, 1), (1, 2)]) {
          canvas.drawRect(
            Rect.fromLTWH(o + cell.$2 * u + 1, o + cell.$1 * u + 1, u - 2, u - 2),
            inkP,
          );
        }

      case 3: // Binairo: alternating filled circles and hollow rings
        final step = s / 3;
        final fillP = Paint()..color = ink;
        final accP = Paint()..color = accent;
        final ringP = Paint()
          ..color = ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6;
        final r = step * 0.28;
        canvas.drawCircle(Offset(step * 0.5, step * 0.5), r, fillP);
        canvas.drawCircle(Offset(step * 1.5, step * 0.5), r, ringP);
        canvas.drawCircle(Offset(step * 2.5, step * 0.5), r, accP);
        canvas.drawCircle(Offset(step * 0.5, step * 1.5), r, ringP);
        canvas.drawCircle(Offset(step * 1.5, step * 1.5), r, accP);
        canvas.drawCircle(Offset(step * 2.5, step * 1.5), r, fillP);
        canvas.drawCircle(Offset(step * 0.5, step * 2.5), r, accP);
        canvas.drawCircle(Offset(step * 1.5, step * 2.5), r, fillP);
        canvas.drawCircle(Offset(step * 2.5, step * 2.5), r, ringP);

      case 4: // Sudoku: crisp 3x3 subgrid with bold inner lines + accent cell
        final step = s / 3;
        final boldP = Paint()
          ..color = ink
          ..strokeWidth = 1.5;
        for (var i = 1; i < 3; i++) {
          canvas.drawLine(Offset(i * step, 1), Offset(i * step, s - 1), boldP);
          canvas.drawLine(Offset(1, i * step), Offset(s - 1, i * step), boldP);
        }
        canvas.drawRect(
          Rect.fromLTWH(2.5, 2.5, step - 5, step - 5),
          Paint()..color = accent.withValues(alpha: 0.22),
        );
        canvas.drawCircle(Offset(step * 0.5, step * 0.5), 2.8, Paint()..color = accent);
        canvas.drawCircle(Offset(step * 1.5, step * 1.5), 2.4, Paint()..color = ink);
        canvas.drawCircle(Offset(step * 2.5, step * 0.5), 2.4, Paint()..color = ink);
        canvas.drawCircle(Offset(step * 1.5, step * 2.5), 2.4, Paint()..color = ink);

      case 5: // Fifteen: 3x3 tiles with bottom-right empty slot
        final u = (s - 10) / 3;
        const o = 5.0;
        for (var r = 0; r < 3; r++) {
          for (var c = 0; c < 3; c++) {
            if (r == 2 && c == 2) continue;
            final isAcc = (r == 2 && c == 1) || (r == 1 && c == 2);
            canvas.drawRect(
              Rect.fromLTWH(o + c * u + 1, o + r * u + 1, u - 2, u - 2),
              Paint()..color = isAcc ? accent : ink.withValues(alpha: 0.85),
            );
          }
        }

      case 6: // Loopover: 3x3 grid + wrap arrows on middle row
        final step = s / 3;
        for (var i = 1; i < 3; i++) {
          canvas.drawLine(Offset(i * step, 1), Offset(i * step, s - 1), gridP);
          canvas.drawLine(Offset(1, i * step), Offset(s - 1, i * step), gridP);
        }
        canvas.drawRect(
          Rect.fromLTWH(2, step + 2, s - 4, step - 4),
          Paint()..color = accent.withValues(alpha: 0.20),
        );
        final arrowP = Paint()
          ..color = accent
          ..strokeWidth = 2.0
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(Offset(s * 0.22, s * 0.5), Offset(s * 0.78, s * 0.5), arrowP);
        canvas.drawLine(Offset(s * 0.66, s * 0.38), Offset(s * 0.78, s * 0.5), arrowP);
        canvas.drawLine(Offset(s * 0.66, s * 0.62), Offset(s * 0.78, s * 0.5), arrowP);
    }
  }

  @override
  bool shouldRepaint(covariant _SimpleGridEmblemPainter oldDelegate) =>
      ink != oldDelegate.ink || accent != oldDelegate.accent || kind != oldDelegate.kind;
}
