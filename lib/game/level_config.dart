/// 关卡配置系统
class LevelConfig {
  final int levelNumber;
  final int rows;
  final int cols;
  final int targetScore;
  final int maxMoves;
  final List<TileType> availableTiles;
  final List<List<CellConfig?>> gridLayout; // null 表示障碍物/空格
  final List<LevelObjective> objectives;
  final LevelDifficulty difficulty;

  const LevelConfig({
    required this.levelNumber,
    required this.rows,
    required this.cols,
    required this.targetScore,
    required this.maxMoves,
    required this.availableTiles,
    required this.gridLayout,
    required this.objectives,
    this.difficulty = LevelDifficulty.normal,
  });
}

/// 单元格配置
class CellConfig {
  final CellType type;
  final int? initialColorIndex; // null 表示随机
  final bool canMove; // 是否可移动
  final bool canMatch; // 是否可匹配消除

  const CellConfig({
    this.type = CellType.normal,
    this.initialColorIndex,
    this.canMove = true,
    this.canMatch = true,
  });
}

/// 单元格类型
enum CellType {
  normal, // 普通格子
  ice, // 冰冻格子（需要匹配两次才能消除）
  stone, // 石头障碍（不可移动）
  bomb, // 炸弹（匹配后爆炸周围）
  portal, // 传送门
  lock, // 锁定格子（需要特殊条件解锁）
}

/// 方块类型
enum TileType {
  normal, // 普通方块
  special, // 特殊方块
  powerUp, // 道具方块
}

/// 关卡目标
class LevelObjective {
  final ObjectiveType type;
  final int target;
  final int? colorIndex; // 特定颜色目标

  const LevelObjective({
    required this.type,
    required this.target,
    this.colorIndex,
  });
}

/// 目标类型
enum ObjectiveType {
  score, // 达到分数
  clearColor, // 消除特定颜色方块数量
  clearAll, // 消除所有方块
  collectItems, // 收集特定物品
  clearObstacles, // 清除障碍物
}

/// 难度等级
enum LevelDifficulty {
  easy,
  normal,
  hard,
  expert,
}

/// 预设关卡
class LevelPresets {
  // 第1关：教学关卡
  static const level1 = LevelConfig(
    levelNumber: 1,
    rows: 6,
    cols: 6,
    targetScore: 1000,
    maxMoves: 20,
    availableTiles: [TileType.normal],
    gridLayout: [
      [_n, _n, _n, _n, _n, _n],
      [_n, _n, _n, _n, _n, _n],
      [_n, _n, _n, _n, _n, _n],
      [_n, _n, _n, _n, _n, _n],
      [_n, _n, _n, _n, _n, _n],
      [_n, _n, _n, _n, _n, _n],
    ],
    objectives: [
      LevelObjective(type: ObjectiveType.score, target: 1000),
    ],
    difficulty: LevelDifficulty.easy,
  );

  // 第2关：加入障碍物
  static const level2 = LevelConfig(
    levelNumber: 2,
    rows: 7,
    cols: 7,
    targetScore: 1500,
    maxMoves: 25,
    availableTiles: [TileType.normal],
    gridLayout: [
      [_n, _n, _n, _n, _n, _n, _n],
      [_n, _n, _n, _n, _n, _n, _n],
      [_n, _n, _s, _s, _s, _n, _n],
      [_n, _n, _s, _s, _s, _n, _n],
      [_n, _n, _s, _s, _s, _n, _n],
      [_n, _n, _n, _n, _n, _n, _n],
      [_n, _n, _n, _n, _n, _n, _n],
    ],
    objectives: [
      LevelObjective(type: ObjectiveType.score, target: 1500),
    ],
    difficulty: LevelDifficulty.normal,
  );

  // 第3关：消除特定颜色
  static const level3 = LevelConfig(
    levelNumber: 3,
    rows: 8,
    cols: 8,
    targetScore: 2000,
    maxMoves: 30,
    availableTiles: [TileType.normal],
    gridLayout: [
      [_n, _n, _n, _n, _n, _n, _n, _n],
      [_n, _n, _n, _n, _n, _n, _n, _n],
      [_n, _n, _i, _i, _i, _i, _n, _n],
      [_n, _n, _i, _n, _n, _i, _n, _n],
      [_n, _n, _i, _n, _n, _i, _n, _n],
      [_n, _n, _i, _i, _i, _i, _n, _n],
      [_n, _n, _n, _n, _n, _n, _n, _n],
      [_n, _n, _n, _n, _n, _n, _n, _n],
    ],
    objectives: [
      LevelObjective(type: ObjectiveType.clearColor, target: 20, colorIndex: 0),
      LevelObjective(type: ObjectiveType.score, target: 2000),
    ],
    difficulty: LevelDifficulty.normal,
  );

  // 快捷常量定义
  static const _n = CellConfig(type: CellType.normal);
  static const _s =
      CellConfig(type: CellType.stone, canMove: false, canMatch: false);
  static const _i = CellConfig(type: CellType.ice);

  /// 获取所有关卡
  static List<LevelConfig> getAllLevels() {
    return _generateAllLevels();
  }

  /// 动态生成60个关卡
  static List<LevelConfig> _generateAllLevels() {
    final levels = <LevelConfig>[];

    for (int i = 1; i <= 60; i++) {
      levels.add(_generateLevel(i));
    }

    return levels;
  }

  /// 根据关卡号生成配置
  static LevelConfig _generateLevel(int levelNumber) {
    // 计算关卡难度进度（0.0 到 1.0）
    final progress = (levelNumber - 1) / 59;

    // 棋盘大小：6x6 到 12x12
    final baseSize = 6 + (progress * 6).floor();
    final rows = baseSize;
    final cols = baseSize;

    // 颜色数量由 Board 类根据关卡号自动处理
    // 前10关3种，10-25关4种，26-40关5种，41+关6种

    // 目标分数：随关卡递增
    final targetScore = 500 + (levelNumber * 100) + (progress * 2000).toInt();

    // 最大步数：根据棋盘大小和难度
    final maxMoves = 20 + (progress * 30).toInt();

    // 难度
    LevelDifficulty difficulty;
    if (levelNumber <= 15) {
      difficulty = LevelDifficulty.easy;
    } else if (levelNumber <= 35) {
      difficulty = LevelDifficulty.normal;
    } else if (levelNumber <= 50) {
      difficulty = LevelDifficulty.hard;
    } else {
      difficulty = LevelDifficulty.expert;
    }

    // 生成网格布局
    final gridLayout = _generateGridLayout(levelNumber, rows, cols);

    // 目标
    final objectives = <LevelObjective>[
      LevelObjective(type: ObjectiveType.score, target: targetScore),
    ];

    // 每10关加入特殊目标
    if (levelNumber % 10 == 0) {
      objectives.add(
        LevelObjective(
          type: ObjectiveType.clearColor,
          target: 30 + (levelNumber ~/ 10) * 10,
          colorIndex: 0,
        ),
      );
    }

    return LevelConfig(
      levelNumber: levelNumber,
      rows: rows,
      cols: cols,
      targetScore: targetScore,
      maxMoves: maxMoves,
      availableTiles: [TileType.normal],
      gridLayout: gridLayout,
      objectives: objectives,
      difficulty: difficulty,
    );
  }

  /// 生成网格布局
  static List<List<CellConfig?>> _generateGridLayout(
    int levelNumber,
    int rows,
    int cols,
  ) {
    final grid = <List<CellConfig?>>[];

    // 障碍物密度随关卡增加
    final obstacleRate = (levelNumber / 60) * 0.3; // 最多30%

    for (int r = 0; r < rows; r++) {
      final row = <CellConfig?>[];
      for (int c = 0; c < cols; c++) {
        // 根据关卡添加不同类型的障碍
        if (levelNumber >= 5 &&
            _shouldAddObstacle(r, c, rows, cols, obstacleRate, levelNumber)) {
          if (levelNumber >= 20 && (r + c) % 7 == 0) {
            row.add(_i); // 冰块
          } else if ((r + c) % 11 == 0) {
            row.add(_s); // 石头
          } else {
            row.add(_n);
          }
        } else {
          row.add(_n);
        }
      }
      grid.add(row);
    }

    return grid;
  }

  /// 判断是否添加障碍物
  static bool _shouldAddObstacle(
    int r,
    int c,
    int rows,
    int cols,
    double rate,
    int level,
  ) {
    // 避免四个角
    if ((r == 0 || r == rows - 1) && (c == 0 || c == cols - 1)) {
      return false;
    }

    // 根据关卡创建不同图案
    if (level % 5 == 0) {
      // 每5关一个十字图案
      return (r == rows ~/ 2 || c == cols ~/ 2);
    } else if (level % 3 == 0) {
      // 每3关一个对角线图案
      return (r == c || r == rows - 1 - c);
    }

    return false;
  }

  /// 根据关卡号获取配置
  static LevelConfig? getLevelByNumber(int levelNumber) {
    final levels = getAllLevels();
    try {
      return levels.firstWhere((level) => level.levelNumber == levelNumber);
    } catch (e) {
      return null;
    }
  }
}
