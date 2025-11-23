import 'package:flutter/foundation.dart';
import 'level_config.dart';

/// 关卡管理器
class LevelManager extends ChangeNotifier {
  int _currentLevel = 1;
  int _currentMoves = 0;
  int _currentScore = 0;
  LevelConfig? _levelConfig;
  Map<ObjectiveType, int> _objectiveProgress = {};

  int get currentLevel => _currentLevel;
  int get currentMoves => _currentMoves;
  int get currentScore => _currentScore;
  LevelConfig? get levelConfig => _levelConfig;
  Map<ObjectiveType, int> get objectiveProgress => _objectiveProgress;

  /// 剩余步数
  int get movesRemaining => (_levelConfig?.maxMoves ?? 0) - _currentMoves;

  /// 是否达成目标
  bool get isObjectiveComplete {
    if (_levelConfig == null) return false;

    for (final objective in _levelConfig!.objectives) {
      final progress = _objectiveProgress[objective.type] ?? 0;
      if (progress < objective.target) return false;
    }
    return true;
  }

  /// 是否游戏结束
  bool get isGameOver {
    return movesRemaining <= 0 || isObjectiveComplete;
  }

  /// 是否胜利
  bool get isVictory {
    return isObjectiveComplete && movesRemaining >= 0;
  }

  /// 加载关卡
  void loadLevel(int levelNumber) {
    _currentLevel = levelNumber;
    _levelConfig = LevelPresets.getLevelByNumber(levelNumber);

    if (_levelConfig == null) {
      print('警告：关卡 $levelNumber 不存在');
      return;
    }

    // 重置关卡状态
    _currentMoves = 0;
    _currentScore = 0;
    _objectiveProgress.clear();

    // 初始化目标进度
    for (final objective in _levelConfig!.objectives) {
      _objectiveProgress[objective.type] = 0;
    }

    notifyListeners();
  }

  /// 增加步数
  void incrementMoves() {
    _currentMoves++;
    notifyListeners();
  }

  /// 增加分数
  void addScore(int points) {
    _currentScore += points;

    // 更新分数目标进度
    for (final objective in _levelConfig?.objectives ?? []) {
      if (objective.type == ObjectiveType.score) {
        _objectiveProgress[ObjectiveType.score] = _currentScore;
      }
    }

    notifyListeners();
  }

  /// 更新目标进度
  void updateObjectiveProgress(ObjectiveType type, int amount) {
    _objectiveProgress[type] = (_objectiveProgress[type] ?? 0) + amount;
    notifyListeners();
  }

  /// 下一关
  void nextLevel() {
    loadLevel(_currentLevel + 1);
  }

  /// 重新开始当前关卡
  void restartLevel() {
    loadLevel(_currentLevel);
  }

  /// 获取目标描述
  String getObjectiveDescription(LevelObjective objective) {
    switch (objective.type) {
      case ObjectiveType.score:
        return '达到 ${objective.target} 分';
      case ObjectiveType.clearColor:
        return '消除 ${objective.target} 个特定颜色方块';
      case ObjectiveType.clearAll:
        return '消除所有方块';
      case ObjectiveType.collectItems:
        return '收集 ${objective.target} 个物品';
      case ObjectiveType.clearObstacles:
        return '清除 ${objective.target} 个障碍物';
    }
  }

  /// 获取目标进度百分比
  double getObjectiveProgressPercent(LevelObjective objective) {
    final progress = _objectiveProgress[objective.type] ?? 0;
    return (progress / objective.target).clamp(0.0, 1.0);
  }
}
