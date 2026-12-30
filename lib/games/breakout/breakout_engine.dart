import 'dart:math';

enum BreakoutVariant {
  macro('大砖闯关', '经典瑞士大砖阵型 · 逐关递进与道具掉落'),
  micro('微粒矩阵', '高密度像素微砖阵 · 凿穿缺口疯狂连击清屏'),
  endless('无尽波次', '清完一波立刻生成新阵 · 极限刷分与连击');

  const BreakoutVariant(this.label, this.description);

  final String label;
  final String description;
}

class BreakoutConfig {
  const BreakoutConfig({
    required this.id,
    required this.label,
    required this.subtitle,
    required this.ballSpeed,
    required this.paddleWidth,
    required this.startingBalls,
    required this.variant,
  });

  final String id;
  final String label;
  final String subtitle;
  final double ballSpeed;
  final double paddleWidth;
  final int startingBalls;
  final BreakoutVariant variant;

  static List<BreakoutConfig> presetsFor(BreakoutVariant v) {
    final isMicro = v == BreakoutVariant.micro;
    return [
      BreakoutConfig(
        id: '${v.name}_standard',
        label: '标准节奏',
        subtitle: isMicro ? '平衡球速 · 畅快凿穿微砖矩阵' : '平衡球速 · 宽适挡板',
        ballSpeed: isMicro ? 0.86 : 0.78,
        paddleWidth: 0.25,
        startingBalls: 1,
        variant: v,
      ),
      BreakoutConfig(
        id: '${v.name}_turbo',
        label: '高速极客',
        subtitle: '1.3× 极速球 · 窄挡板高倍率',
        ballSpeed: isMicro ? 1.08 : 1.02,
        paddleWidth: 0.20,
        startingBalls: 1,
        variant: v,
      ),
      BreakoutConfig(
        id: '${v.name}_multiball',
        label: '多球狂潮',
        subtitle: '开局双球 · 道具掉率翻倍',
        ballSpeed: isMicro ? 0.90 : 0.84,
        paddleWidth: 0.26,
        startingBalls: 2,
        variant: v,
      ),
    ];
  }

  String get recordKey => 'breakout_$id';
}

enum BreakoutPowerType { wide, multi, pierce }

class BreakoutBall {
  BreakoutBall({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    this.stuckToPaddle = false,
  });

  double x;
  double y;
  double vx;
  double vy;
  bool stuckToPaddle;
}

class BreakoutBrick {
  BreakoutBrick({
    required this.x,
    required this.y,
    required this.w,
    required this.h,
    required this.hp,
    required this.maxHp,
    required this.accent,
    this.isWall = false,
  });

  final double x;
  final double y;
  final double w;
  final double h;
  int hp;
  final int maxHp;
  final bool accent;
  final bool isWall;
}

class BreakoutPowerUp {
  BreakoutPowerUp({
    required this.x,
    required this.y,
    required this.type,
  });

  double x;
  double y;
  final BreakoutPowerType type;
}

class BreakoutParticle {
  BreakoutParticle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.life,
    required this.accent,
  });

  double x;
  double y;
  double vx;
  double vy;
  double life;
  final bool accent;
}

enum BreakoutEvent {
  none,
  wallHit,
  paddleHit,
  brickHit,
  brickBreak,
  powerUp,
  lifeLost,
  stageClear,
  gameOver,
}

class BreakoutEngine {
  BreakoutEngine(this.config, {int? seed}) : _rng = Random(seed) {
    _paddleWidth = config.paddleWidth;
    _loadStage(1);
    _spawnStartingBalls();
  }

  static const double worldW = 1.0;
  static const double worldH = 1.45;
  static const double paddleY = 1.33;
  static const double paddleH = 0.028;

  final BreakoutConfig config;
  final Random _rng;

  double get ballRadius =>
      config.variant == BreakoutVariant.micro ? 0.0135 : 0.017;

  double paddleX = 0.5;
  double _prevPaddleX = 0.5;
  double _paddleVx = 0.0;
  late double _paddleWidth;
  double get paddleWidth => _paddleWidth;

  int score = 0;
  int lives = 3;
  int stage = 1;
  int combo = 0;
  int maxCombo = 0;
  int bricksDestroyed = 0;
  bool isGameOver = false;
  bool isPaused = false;

  double wideTimer = 0.0;
  double pierceTimer = 0.0;

  final List<BreakoutBall> balls = [];
  final List<BreakoutBrick> bricks = [];
  final List<BreakoutPowerUp> powerUps = [];
  final List<BreakoutParticle> particles = [];

  bool get hasStuckBall => balls.any((b) => b.stuckToPaddle);

  void setPaddleNormalizedX(double normX) {
    final half = _paddleWidth / 2;
    paddleX = normX.clamp(half + 0.01, worldW - half - 0.01);
    for (final b in balls) {
      if (b.stuckToPaddle) {
        b.x = paddleX;
        b.y = paddleY - paddleH / 2 - ballRadius - 0.002;
      }
    }
  }

  void launchStuckBalls() {
    if (isGameOver || isPaused) return;
    final speed = _currentBallSpeed;
    var offset = -0.22;
    for (final b in balls) {
      if (!b.stuckToPaddle) continue;
      b.stuckToPaddle = false;
      final angle = -pi / 2 +
          (balls.length > 1 ? offset : (_rng.nextDouble() - 0.5) * 0.35);
      offset += 0.44;
      b.vx = cos(angle) * speed;
      b.vy = sin(angle) * speed;
    }
  }

  double get _currentBallSpeed =>
      config.ballSpeed * (1.0 + (stage - 1) * 0.04).clamp(1.0, 1.42);

  void _spawnStartingBalls() {
    balls.clear();
    for (var i = 0; i < config.startingBalls; i++) {
      balls.add(
        BreakoutBall(
          x: paddleX,
          y: paddleY - paddleH / 2 - ballRadius - 0.002,
          vx: 0,
          vy: 0,
          stuckToPaddle: true,
        ),
      );
    }
  }

  void _loadStage(int stageNum) {
    stage = stageNum;
    bricks.clear();
    powerUps.clear();

    if (config.variant == BreakoutVariant.micro) {
      _loadMicroStage(stageNum);
    } else {
      _loadMacroStage(stageNum);
    }
  }

  void _loadMacroStage(int stageNum) {
    const cols = 8;
    const rows = 6;
    const marginX = 0.04;
    const topY = 0.11;
    const gap = 0.012;
    final brickW = (worldW - marginX * 2 - gap * (cols - 1)) / cols;
    const brickH = 0.048;

    final pattern = (stageNum - 1) % 4;
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final include = switch (pattern) {
          0 => true,
          1 => (r + c).isEven || r == 0 || r == rows - 1,
          2 => (c - 3.5).abs() + (r - 2.5).abs() <= 4.2,
          _ => c != 3 && c != 4 || r == 0 || r == rows - 1,
        };
        if (!include) continue;

        final hp = (r == 0 && stageNum >= 2)
            ? 3
            : (r <= 1 || (stageNum >= 3 && (r + c) % 3 == 0))
                ? 2
                : 1;
        bricks.add(
          BreakoutBrick(
            x: marginX + c * (brickW + gap),
            y: topY + r * (brickH + gap),
            w: brickW,
            h: brickH,
            hp: hp,
            maxHp: hp,
            accent: hp >= 2,
          ),
        );
      }
    }
  }

  /// High-density pixel/micro-brick matrix (24×18) with fortress core & corridors.
  void _loadMicroStage(int stageNum) {
    const cols = 24;
    const rows = 18;
    const marginX = 0.025;
    const topY = 0.08;
    const gap = 0.0055;
    final cellW = (worldW - marginX * 2 - gap * (cols - 1)) / cols;
    final cellH = cellW * 0.96;

    final pattern = (stageNum - 1) % 3;

    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        // 0 = empty, 1 = normal ink brick, 2 = accent core brick, 3 = reinforced frame (2 HP)
        var kind = 0;

        if (pattern == 0) {
          // Iconic Fortress Core + Flanking Pillars + Corridors (Screenshot 1!)
          if (r == 0) {
            kind = 3; // Top roof bar
          } else if (c <= 4 || c >= 19) {
            if (r == rows - 1 || c == 4 || c == 19) {
              kind = 3; // Side frame
            } else {
              kind = 1; // Side pillars
            }
          } else if (c >= 6 && c <= 17 && r >= 2 && r <= rows - 1) {
            if (c == 6 || c == 17 || r == rows - 1) {
              kind = 3; // Vault outer armor
            } else {
              kind = 2; // Huge accent core!
            }
          }
        } else if (pattern == 1) {
          // Concentric Swiss Vault with center breach lane
          final dist = max((c - 11.5).abs() / 11.5, (r - 8.5).abs() / 8.5);
          if (c == 11 || c == 12) {
            kind = r <= 1 ? 3 : 0; // Narrow center shaft
          } else if (dist > 0.85) {
            kind = 3;
          } else if (dist > 0.55) {
            kind = 1;
          } else {
            kind = 2;
          }
        } else {
          // Twin Citadels
          if (r == 0) {
            kind = 3;
          } else if ((c >= 2 && c <= 9) || (c >= 14 && c <= 21)) {
            if (r >= 2 && r <= 15) {
              final edge = c == 2 || c == 9 || c == 14 || c == 21 || r == 15;
              kind = edge ? 3 : 2;
            }
          } else if (c == 0 || c == 23) {
            kind = 1;
          }
        }

        if (kind == 0) continue;
        final hp = kind == 3 ? (stageNum >= 2 ? 2 : 2) : 1;
        bricks.add(
          BreakoutBrick(
            x: marginX + c * (cellW + gap),
            y: topY + r * (cellH + gap),
            w: cellW,
            h: cellH,
            hp: hp,
            maxHp: hp,
            accent: kind == 2,
            isWall: kind == 3,
          ),
        );
      }
    }
  }

  List<BreakoutEvent> step(double dt) {
    final events = <BreakoutEvent>[];
    if (isGameOver || isPaused) return events;

    final clampedDt = dt.clamp(0.001, 0.033);

    // Smoothly estimate paddle horizontal velocity for pseudo-physics spin!
    final instVx = (paddleX - _prevPaddleX) / clampedDt;
    _paddleVx = _paddleVx * 0.55 + instVx * 0.45;
    _prevPaddleX = paddleX;

    if (wideTimer > 0) {
      wideTimer = max(0, wideTimer - clampedDt);
      if (wideTimer == 0) {
        _paddleWidth = config.paddleWidth;
        setPaddleNormalizedX(paddleX);
      }
    }
    if (pierceTimer > 0) {
      pierceTimer = max(0, pierceTimer - clampedDt);
    }

    for (var i = particles.length - 1; i >= 0; i--) {
      final p = particles[i];
      p.x += p.vx * clampedDt;
      p.y += p.vy * clampedDt;
      p.vy += 1.4 * clampedDt;
      p.life -= clampedDt * 2.8;
      if (p.life <= 0) particles.removeAt(i);
    }

    for (var i = powerUps.length - 1; i >= 0; i--) {
      final pu = powerUps[i];
      pu.y += 0.36 * clampedDt;
      final hitPaddle = (pu.y + 0.022 >= paddleY - paddleH / 2) &&
          (pu.y - 0.022 <= paddleY + paddleH / 2) &&
          (pu.x >= paddleX - _paddleWidth / 2 - 0.022) &&
          (pu.x <= paddleX + _paddleWidth / 2 + 0.022);
      if (hitPaddle) {
        _applyPowerUp(pu.type);
        powerUps.removeAt(i);
        events.add(BreakoutEvent.powerUp);
      } else if (pu.y > worldH + 0.05) {
        powerUps.removeAt(i);
      }
    }

    final rBall = ballRadius;
    const subSteps = 4;
    final subDt = clampedDt / subSteps;

    for (var s = 0; s < subSteps; s++) {
      for (var bi = balls.length - 1; bi >= 0; bi--) {
        final b = balls[bi];
        if (b.stuckToPaddle) continue;

        b.x += b.vx * subDt;
        b.y += b.vy * subDt;

        if (b.x - rBall < 0) {
          b.x = rBall;
          b.vx = b.vx.abs();
          events.add(BreakoutEvent.wallHit);
        } else if (b.x + rBall > worldW) {
          b.x = worldW - rBall;
          b.vx = -b.vx.abs();
          events.add(BreakoutEvent.wallHit);
        }
        if (b.y - rBall < 0) {
          b.y = rBall;
          b.vy = b.vy.abs();
          events.add(BreakoutEvent.wallHit);
        }

        // Paddle collision with Position + Paddle-Velocity Spin pseudo-physics!
        if (b.vy > 0 &&
            b.y + rBall >= paddleY - paddleH / 2 &&
            b.y - rBall <= paddleY + paddleH / 2 &&
            b.x >= paddleX - _paddleWidth / 2 - rBall * 0.7 &&
            b.x <= paddleX + _paddleWidth / 2 + rBall * 0.7) {
          b.y = paddleY - paddleH / 2 - rBall;
          final hitRel = ((b.x - paddleX) / (_paddleWidth / 2)).clamp(-1.0, 1.0);
          final spinBias = (_paddleVx * 0.22).clamp(-0.55, 0.55);
          final combined = (hitRel * 0.85 + spinBias).clamp(-1.0, 1.0);
          final bounceAngle = -pi / 2 + combined * (pi * 0.37);
          final speed = _currentBallSpeed;
          b.vx = cos(bounceAngle) * speed;
          b.vy = sin(bounceAngle) * speed;
          combo = 0;
          events.add(BreakoutEvent.paddleHit);
        }

        // Brick collisions (Circle vs AABB)
        for (var i = bricks.length - 1; i >= 0; i--) {
          final br = bricks[i];
          final closestX = b.x.clamp(br.x, br.x + br.w);
          final closestY = b.y.clamp(br.y, br.y + br.h);
          final dx = b.x - closestX;
          final dy = b.y - closestY;
          if (dx * dx + dy * dy <= rBall * rBall) {
            if (pierceTimer <= 0) {
              if (dx.abs() > dy.abs()) {
                b.vx = dx >= 0 ? b.vx.abs() : -b.vx.abs();
              } else {
                b.vy = dy >= 0 ? b.vy.abs() : -b.vy.abs();
              }
            }
            br.hp--;
            combo++;
            if (combo > maxCombo) maxCombo = combo;

            if (br.hp <= 0) {
              final basePts = config.variant == BreakoutVariant.micro ? 25 : 100;
              score += basePts * (1 + (combo ~/ 5));
              bricksDestroyed++;
              _spawnShatter(br);
              _maybeSpawnPowerUp(br);
              bricks.removeAt(i);
              events.add(BreakoutEvent.brickBreak);
            } else {
              score += config.variant == BreakoutVariant.micro ? 10 : 35;
              events.add(BreakoutEvent.brickHit);
            }
            if (pierceTimer <= 0) break;
          }
        }

        if (b.y - rBall > worldH) {
          balls.removeAt(bi);
        }
      }
    }

    if (balls.isEmpty && !isGameOver) {
      lives--;
      combo = 0;
      if (lives <= 0) {
        isGameOver = true;
        events.add(BreakoutEvent.gameOver);
      } else {
        wideTimer = 0;
        pierceTimer = 0;
        _paddleWidth = config.paddleWidth;
        _spawnStartingBalls();
        events.add(BreakoutEvent.lifeLost);
      }
    }

    if (bricks.isEmpty && !isGameOver) {
      score += 500 * stage;
      _loadStage(stage + 1);
      _spawnStartingBalls();
      events.add(BreakoutEvent.stageClear);
    }

    return events;
  }

  void _applyPowerUp(BreakoutPowerType type) {
    switch (type) {
      case BreakoutPowerType.wide:
        wideTimer = 10.0;
        _paddleWidth = (config.paddleWidth * 1.45).clamp(0.24, 0.44);
        setPaddleNormalizedX(paddleX);
      case BreakoutPowerType.pierce:
        pierceTimer = 6.0;
      case BreakoutPowerType.multi:
        if (balls.isEmpty) return;
        final src = balls.first;
        final speed = _currentBallSpeed;
        for (final delta in const [-0.32, 0.32]) {
          if (balls.length >= 8) break;
          final baseAngle =
              src.stuckToPaddle ? -pi / 2 : atan2(src.vy, src.vx);
          final a = baseAngle + delta;
          balls.add(
            BreakoutBall(
              x: src.x,
              y: src.y,
              vx: cos(a) * speed,
              vy: sin(a) * speed,
            ),
          );
        }
    }
  }

  void _spawnShatter(BreakoutBrick br) {
    if (particles.length > 90) return;
    final count = config.variant == BreakoutVariant.micro ? 3 : 6;
    final cx = br.x + br.w / 2;
    final cy = br.y + br.h / 2;
    for (var i = 0; i < count; i++) {
      final a = _rng.nextDouble() * pi * 2;
      final spd = 0.2 + _rng.nextDouble() * 0.45;
      particles.add(
        BreakoutParticle(
          x: cx,
          y: cy,
          vx: cos(a) * spd,
          vy: sin(a) * spd - 0.12,
          life: 1.0,
          accent: br.accent,
        ),
      );
    }
  }

  void _maybeSpawnPowerUp(BreakoutBrick br) {
    if (powerUps.length >= 5) return;
    final baseChance = config.variant == BreakoutVariant.micro ? 0.045 : 0.14;
    final chance = config.startingBalls > 1 ? baseChance * 1.7 : baseChance;
    if (_rng.nextDouble() > chance) return;
    final types = BreakoutPowerType.values;
    powerUps.add(
      BreakoutPowerUp(
        x: br.x + br.w / 2,
        y: br.y + br.h / 2,
        type: types[_rng.nextInt(types.length)],
      ),
    );
  }
}
