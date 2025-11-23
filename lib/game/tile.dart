import 'dart:ui';
import 'dart:math';
import 'package:flame/components.dart';
import 'package:flame/extensions.dart';
import 'package:flame/effects.dart';
import 'package:flutter/material.dart';
import 'explosion_effect.dart';

// 特殊方块类型
enum SpecialType {
  none, // 普通方块
  horizontal, // 横向消除（4连横向）
  vertical, // 纵向消除（4连纵向）
  bomb, // 范围爆炸（L/T形）
  rainbow, // 彩虹糖（5连或更多）
}

class Tile extends PositionComponent {
  Tile({
    required this.row,
    required this.col,
    required this.colorIndex,
    this.specialType = SpecialType.none,
  }) {
    size = Vector2(tileSize, tileSize);
  }

  static double tileSize = 64.0; // becomes responsive, set from game
  int row;
  int col;
  int colorIndex;
  SpecialType specialType;
  bool markedForRemoval = false;
  bool highlighted = false; // for user selection / drag feedback
  bool candidateHighlighted = false; // prospective swap target during drag
  bool _isSelected = false; // 跟踪选择状态
  double _selectionScale = 1.0; // 选择时的缩放值
  double _wriggleTime = 0.0; // 蠕动动画时间计数器
  double _wrigglePhase = 0.0; // 每个方块的随机相位偏移

  static final List<Color> palette = [
    const Color(0xFFFF1744), // 鲜艳红色
    const Color(0xFFFFEB3B), // 鲜艳黄色
    const Color(0xFF00E676), // 鲜艳绿色
    const Color(0xFF00B0FF), // 鲜艳蓝色
    const Color(0xFFD500F9), // 鲜艳紫色
    const Color(0xFFFF6D00), // 鲜艳橙色
  ];

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    // 为每个方块生成随机相位，让蠕动效果更自然
    _wrigglePhase = (row * 7 + col * 13) % 100 / 100.0 * 6.28; // 0-2π
  }

  @override
  void update(double dt) {
    super.update(dt);

    // 更新蠕动动画时间
    _wriggleTime += dt;

    // 平滑过渡缩放效果
    if (_isSelected) {
      _selectionScale += (1.15 - _selectionScale) * 10 * dt;
    } else {
      _selectionScale += (1.0 - _selectionScale) * 10 * dt;
    }
  }

  @override
  void render(Canvas canvas) {
    final paint = Paint()..color = palette[colorIndex];
    final center = Offset(tileSize / 2, tileSize / 2);
    final baseRadius = (tileSize / 2) * 0.85; // 缩小到85%
    final radius = baseRadius * _selectionScale;

    // 生物蠕动效果：使用Path绘制不规则圆形
    final path = Path();
    const segments = 36; // 分成36段
    for (int i = 0; i <= segments; i++) {
      final angle = (i / segments) * 2 * 3.14159;

      // 多层波动叠加，创造复杂的蠕动效果
      final wave1 =
          sin((_wriggleTime + _wrigglePhase) * 2.0 + angle * 3) * 0.08;
      final wave2 =
          sin((_wriggleTime + _wrigglePhase) * 1.5 + angle * 5) * 0.05;
      final wave3 =
          cos((_wriggleTime + _wrigglePhase) * 2.5 + angle * 2) * 0.06;

      final wriggleFactor = 1.0 + wave1 + wave2 + wave3;
      final r = radius * wriggleFactor;

      final x = center.dx + cos(angle) * r;
      final y = center.dy + sin(angle) * r;

      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();

    // 如果被选中，绘制发光效果
    if (_isSelected) {
      final glowPaint = Paint()
        ..color = palette[colorIndex].withValues(alpha: 0.3)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
      canvas.drawPath(path, glowPaint);
    }

    // 绘制蠕动的圆形方块
    canvas.drawPath(path, paint);

    // 绘制特殊方块标识
    _renderSpecialIcon(canvas, center, radius);

    if (highlighted) {
      final border = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = Colors.white;
      canvas.drawCircle(center, radius - 2, border);
    }
    if (candidateHighlighted) {
      final border = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = Colors.yellowAccent;
      canvas.drawCircle(center, radius - 2, border);
    }
    if (markedForRemoval) {
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.6)
          ..blendMode = BlendMode.srcATop,
      );
    }
  }

  // 渲染特殊方块图标
  void _renderSpecialIcon(Canvas canvas, Offset center, double radius) {
    final iconPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    final iconSize = radius * 0.5;

    switch (specialType) {
      case SpecialType.horizontal:
        // 横向箭头 <-->
        canvas.drawLine(
          Offset(center.dx - iconSize, center.dy),
          Offset(center.dx + iconSize, center.dy),
          iconPaint,
        );
        // 左箭头
        canvas.drawLine(
          Offset(center.dx - iconSize, center.dy),
          Offset(center.dx - iconSize + 6, center.dy - 4),
          iconPaint,
        );
        canvas.drawLine(
          Offset(center.dx - iconSize, center.dy),
          Offset(center.dx - iconSize + 6, center.dy + 4),
          iconPaint,
        );
        // 右箭头
        canvas.drawLine(
          Offset(center.dx + iconSize, center.dy),
          Offset(center.dx + iconSize - 6, center.dy - 4),
          iconPaint,
        );
        canvas.drawLine(
          Offset(center.dx + iconSize, center.dy),
          Offset(center.dx + iconSize - 6, center.dy + 4),
          iconPaint,
        );
        break;

      case SpecialType.vertical:
        // 纵向箭头 ↑↓
        canvas.drawLine(
          Offset(center.dx, center.dy - iconSize),
          Offset(center.dx, center.dy + iconSize),
          iconPaint,
        );
        // 上箭头
        canvas.drawLine(
          Offset(center.dx, center.dy - iconSize),
          Offset(center.dx - 4, center.dy - iconSize + 6),
          iconPaint,
        );
        canvas.drawLine(
          Offset(center.dx, center.dy - iconSize),
          Offset(center.dx + 4, center.dy - iconSize + 6),
          iconPaint,
        );
        // 下箭头
        canvas.drawLine(
          Offset(center.dx, center.dy + iconSize),
          Offset(center.dx - 4, center.dy + iconSize - 6),
          iconPaint,
        );
        canvas.drawLine(
          Offset(center.dx, center.dy + iconSize),
          Offset(center.dx + 4, center.dy + iconSize - 6),
          iconPaint,
        );
        break;

      case SpecialType.bomb:
        // 炸弹图标 - 星形爆炸
        final bombPaint = Paint()
          ..color = Colors.white
          ..style = PaintingStyle.fill;
        for (int i = 0; i < 8; i++) {
          final angle = (i / 8) * 2 * 3.14159;
          final x = center.dx + cos(angle) * iconSize * 0.4;
          final y = center.dy + sin(angle) * iconSize * 0.4;
          canvas.drawCircle(Offset(x, y), 3, bombPaint);
        }
        canvas.drawCircle(center, iconSize * 0.25, bombPaint);
        break;

      case SpecialType.rainbow:
        // 彩虹糖 - 多彩星星
        final starPaint = Paint()
          ..style = PaintingStyle.fill
          ..strokeWidth = 2;
        final colors = [
          Colors.red,
          Colors.yellow,
          Colors.green,
          Colors.blue,
          Colors.purple,
        ];
        for (int i = 0; i < 5; i++) {
          final angle = (i / 5) * 2 * 3.14159 - 3.14159 / 2;
          final x = center.dx + cos(angle) * iconSize * 0.5;
          final y = center.dy + sin(angle) * iconSize * 0.5;
          starPaint.color = colors[i];
          // 绘制小星星
          final path = Path();
          for (int j = 0; j < 5; j++) {
            final a = (j / 5) * 2 * 3.14159 - 3.14159 / 2;
            final r = j % 2 == 0 ? 4.0 : 2.0;
            final px = x + cos(a) * r;
            final py = y + sin(a) * r;
            if (j == 0) {
              path.moveTo(px, py);
            } else {
              path.lineTo(px, py);
            }
          }
          path.close();
          canvas.drawPath(path, starPaint);
        }
        break;

      case SpecialType.none:
        break;
    }
  }

  void setSelected(bool selected) {
    _isSelected = selected;
    if (selected) {
      // 添加弹跳效果：放大后自动缩回
      add(
        ScaleEffect.by(
          Vector2.all(1.15),
          EffectController(
            duration: 0.15,
            reverseDuration: 0.15,
            curve: Curves.easeOutBack,
          ),
        ),
      );
    } else {
      // 取消选择时也添加回弹动画
      add(
        ScaleEffect.to(
          Vector2.all(1.0),
          EffectController(
            duration: 0.2,
            curve: Curves.easeInOut,
          ),
        ),
      );
    }
  }

  Future<void> animateRemoval() async {
    markedForRemoval = true;

    // 在方块中心创建爆炸效果
    final tileCenter = Vector2(tileSize / 2, tileSize / 2);

    // 特殊方块有更大的爆炸效果
    final particleCount = specialType != SpecialType.none ? 50 : 25;
    final explosion = ExplosionEffect(
      center: tileCenter,
      color: palette[colorIndex],
      particleCount: particleCount,
    );
    add(explosion);

    // 直接移除方块，只显示爆炸效果
    add(RemoveEffect(delay: 0.05));
    await Future.delayed(const Duration(milliseconds: 100));
  }
}
