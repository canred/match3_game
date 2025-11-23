# 消消乐 Match-3 游戏 (Flutter + Flame)

本示例项目展示如何使用 Flutter 与 Flame 引擎实现一个基础的消消乐 (Match-3) 游戏，包括：
- 棋盘初始化与随机彩色方块
- 方块拖拽/点击选择交换
- 匹配检测 (>=3 连) 与连锁消除、下落与填充
- 分数统计与简单动画效果

> 由于此环境未执行 `flutter create`，这里只提供核心 `lib/` 与 `pubspec.yaml` 内容。请在本地先创建 Flutter 项目再覆盖文件。

## 本地初始化步骤
```bash
# 1. 创建 Flutter 项目骨架
flutter create match3_game
cd match3_game

# 2. 替换生成的 pubspec.yaml 与 lib/ 目录内容为此仓库提供版本
# (复制本仓库的 pubspec.yaml 与 lib/ 覆盖对应文件)

# 3. 获取依赖
flutter pub get

# 4. 运行游戏
flutter run
```

## 依赖
- Flutter (3.x+) 建议
- Flame (1.x 最新版)

## 目录结构
```
lib/
  main.dart                # 入口，挂载 Match3Game
  game/
    match3_game.dart       # Game 类与生命周期
    board.dart             # 棋盘逻辑：初始化/匹配/下落/填充
    tile.dart              # 方块组件：渲染与动画
```

## 后续可扩展点
- 特殊方块（炸弹、彩虹）
- 关卡与目标条件
- 更丰富的粒子/声音效果
- 保存最高分与数据持久化

欢迎继续拓展，祝编码愉快！
