import 'dart:math';
import 'package:flame/components.dart';
import 'package:flame/effects.dart';
import 'package:flutter/material.dart';

/// 爆炸粒子效果组件
class ExplosionEffect extends PositionComponent {
  ExplosionEffect({
    required Vector2 center,
    required Color color,
    int particleCount = 25,
  })  : _color = color,
        _particleCount = particleCount {
    position = center;
    size = Vector2.zero();
  }

  final Color _color;
  final int _particleCount;
  final List<_Particle> _particles = [];
  final _rand = Random();

  @override
  Future<void> onLoad() async {
    await super.onLoad();

    // 第一层：主爆发粒子（烟花核心）- 存活5秒以便触发和展示二次爆炸
    for (int i = 0; i < _particleCount * 2; i++) {
      final angle =
          (i / (_particleCount * 2)) * 2 * pi + _rand.nextDouble() * 0.2;
      final speed = 300.0 + _rand.nextDouble() * 300.0; // 超高速飞出
      final vx = cos(angle) * speed;
      final vy = sin(angle) * speed;

      _particles.add(_Particle(
        velocity: Vector2(vx, vy),
        lifetime: 5.0, // 存活5秒以便触发2秒时的二次爆炸
        size: 6.0 + _rand.nextDouble() * 8.0,
        color: _color,
        mainExplosionDuration: 1.0, // 主爆炸视觉效果持续1秒
      ));
    }

    // 第二层：大型发光粒子 - 存活5秒
    for (int i = 0; i < _particleCount; i++) {
      final angle = _rand.nextDouble() * 2 * pi;
      final speed = 220.0 + _rand.nextDouble() * 250.0;
      final vx = cos(angle) * speed;
      final vy = sin(angle) * speed;

      _particles.add(_Particle(
        velocity: Vector2(vx, vy),
        lifetime: 5.0,
        size: 8.0 + _rand.nextDouble() * 10.0,
        color: _color.withValues(alpha: 0.9),
        mainExplosionDuration: 1.0,
      ));
    }

    // 第三层：明亮白色火花（烟花闪光）- 存活5秒
    for (int i = 0; i < 20; i++) {
      final angle = (i / 20) * 2 * pi;
      final speed = 400.0 + _rand.nextDouble() * 250.0; // 最快的粒子
      final vx = cos(angle) * speed;
      final vy = sin(angle) * speed;

      _particles.add(_Particle(
        velocity: Vector2(vx, vy),
        lifetime: 5.0,
        size: 5.0 + _rand.nextDouble() * 6.0,
        color: Colors.white,
        mainExplosionDuration: 1.0,
      ));
    }

    // 第四层：彩色拖尾粒子 - 存活5秒
    for (int i = 0; i < 15; i++) {
      final angle = _rand.nextDouble() * 2 * pi;
      final speed = 250.0 + _rand.nextDouble() * 200.0;
      final vx = cos(angle) * speed;
      final vy = sin(angle) * speed;

      _particles.add(_Particle(
        velocity: Vector2(vx, vy),
        lifetime: 5.0,
        size: 7.0 + _rand.nextDouble() * 9.0,
        color: _color.withValues(alpha: 0.75),
        mainExplosionDuration: 1.0,
      ));
    }

    // 第五层：黄色/橙色火花（热量感）- 存活5秒
    for (int i = 0; i < 12; i++) {
      final angle = _rand.nextDouble() * 2 * pi;
      final speed = 320.0 + _rand.nextDouble() * 220.0;
      final vx = cos(angle) * speed;
      final vy = sin(angle) * speed;

      _particles.add(_Particle(
        velocity: Vector2(vx, vy),
        lifetime: 5.0,
        size: 6.0 + _rand.nextDouble() * 8.0,
        color: Colors.orange.withValues(alpha: 0.9),
        mainExplosionDuration: 1.0,
      ));
    }

    // 爆炸效果自动移除 - 主爆炸1秒 + 1秒延迟 + 子粒子3秒 = 5.5秒总持续时间
    add(
      RemoveEffect(delay: 5.5),
    );
  }

  @override
  void update(double dt) {
    super.update(dt);
    for (final particle in _particles) {
      particle.update(dt);
    }
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);

    final paint = Paint();

    for (final particle in _particles) {
      if (particle.isAlive) {
        final timeSinceStart = particle.maxLifetime - particle.lifetime;
        final progress = particle.lifetime / particle.maxLifetime;

        // 主爆炸阶段（前mainExplosionDuration秒）：正常渲染
        // 之后快速淡出，只保留子粒子
        double alpha;
        if (timeSinceStart < particle.mainExplosionDuration) {
          // 主爆炸阶段：正常透明度
          alpha = progress.clamp(0.0, 1.0);
        } else {
          // 主爆炸后快速淡出（0.2秒内完全透明）
          final fadeProgress =
              (timeSinceStart - particle.mainExplosionDuration) / 0.2;
          alpha = (1.0 - fadeProgress).clamp(0.0, 1.0) * progress;
        }

        // 烟花效果：初期快速放大，中期保持，后期淡出
        double sizeMultiplier;
        if (progress > 0.75) {
          sizeMultiplier = 0.8 + (progress - 0.75) * 2.4; // 初始爆发
        } else if (progress > 0.25) {
          sizeMultiplier = 1.3; // 保持明亮
        } else {
          sizeMultiplier = progress * 4; // 快速淡出
        }

        final pos = Offset(particle.position.x, particle.position.y);
        final radius = particle.size * sizeMultiplier;

        // 绘制外层光晕（烟花拖尾）
        if (progress > 0.4) {
          paint.color = particle.color.withValues(alpha: alpha * 0.3);
          canvas.drawCircle(pos, radius * 2.0, paint);
        }

        // 绘制主粒子
        paint.color = particle.color.withValues(alpha: alpha);
        canvas.drawCircle(pos, radius, paint);

        // 绘制明亮的中心高光（烟花核心）
        if (progress > 0.5) {
          paint.color = Colors.white.withValues(alpha: alpha * 0.8);
          canvas.drawCircle(pos, radius * 0.4, paint);
        }
      }

      // 绘制二次爆炸的子粒子
      for (final sub in particle.subParticles) {
        if (sub.isAlive) {
          final subProgress = sub.lifetime / sub.maxLifetime;
          final subAlpha = subProgress.clamp(0.0, 1.0);

          paint.color = sub.color.withValues(alpha: subAlpha);
          canvas.drawCircle(
            Offset(sub.position.x, sub.position.y),
            sub.size * subAlpha,
            paint,
          );
        }
      }
    }
  }
}

/// 单个粒子
class _Particle {
  _Particle({
    required this.velocity,
    required this.lifetime,
    required this.size,
    required this.color,
    this.mainExplosionDuration = 1.0, // 主爆炸视觉效果持续时间
  }) : maxLifetime = lifetime;

  Vector2 position = Vector2.zero();
  Vector2 velocity;
  double lifetime;
  final double maxLifetime;
  final double mainExplosionDuration; // 主爆炸阶段持续时间
  final double size;
  final Color color;
  bool hasExploded = false; // 是否已经发生二次爆炸
  final List<_SubParticle> subParticles = []; // 二次爆炸产生的子粒子

  bool get isAlive => lifetime > 0;

  void update(double dt) {
    if (!isAlive) return;

    // 更新位置
    position += velocity * dt;

    // 减少生命周期
    lifetime -= dt;

    // 轻微重力（让烟花自然下落但不会太快）
    velocity.y += 180 * dt;

    // 较小的空气阻力（让粒子飞得更远）
    velocity *= 0.99;

    // 二次爆炸：2秒时触发（主爆炸1秒 + 飞行1秒）
    // 当主粒子已经「死亡」（lifetime <= 0）且经过1秒后触发
    final timeSinceStart = maxLifetime - lifetime;
    if (!hasExploded && timeSinceStart >= 2.0) {
      hasExploded = true;
      _createSubExplosion();
    }

    // 更新子粒子
    for (final sub in subParticles) {
      sub.update(dt);
    }
  }

  void _createSubExplosion() {
    // 创建 4-8 个小粒子从当前位置爆发
    final rand = Random();
    final count = 4 + rand.nextInt(5);

    for (int i = 0; i < count; i++) {
      final angle = (i / count) * 2 * pi + rand.nextDouble() * 0.5;
      final speed = 80.0 + rand.nextDouble() * 100.0; // 较慢的速度
      final vx = cos(angle) * speed;
      final vy = sin(angle) * speed;

      subParticles.add(_SubParticle(
        position: position.clone(),
        velocity: Vector2(vx, vy),
        lifetime: 3.0, // 子粒子生命周期3秒
        size: 2.0 + rand.nextDouble() * 3.0,
        color: color.withValues(alpha: 0.8),
      ));
    }
  }
}

/// 二次爆炸的子粒子
class _SubParticle {
  _SubParticle({
    required this.position,
    required this.velocity,
    required this.lifetime,
    required this.size,
    required this.color,
  }) : maxLifetime = lifetime;

  Vector2 position;
  Vector2 velocity;
  double lifetime;
  final double maxLifetime;
  final double size;
  final Color color;

  bool get isAlive => lifetime > 0;

  void update(double dt) {
    if (!isAlive) return;

    position += velocity * dt;
    lifetime -= dt;

    // 更强的重力让子粒子快速下落
    velocity.y += 220 * dt;

    // 更快的衰减
    velocity *= 0.96;
  }
}
