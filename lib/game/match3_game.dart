import 'dart:async';
import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'dart:math';
import 'board.dart';
import 'tile.dart';
import 'level_manager.dart';

class Match3Game extends FlameGame {
  Board? board; // 改为可空类型
  final scoreNotifier = ValueNotifier<int>(0);
  final boardNotifier = ValueNotifier<Board?>(null); // 通知 board 变化
  final levelManager = LevelManager();
  bool _isProcessing = false;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    // 加载第一关
    levelManager.loadLevel(1);
    levelManager.addListener(_onLevelChanged);

    _initializeBoard();
  }

  void _initializeBoard() {
    final config = levelManager.levelConfig;
    if (config == null) return;

    // Responsive tile sizing based on current viewport
    final availableW = size.x * 0.9;
    final availableH = size.y * 0.9;
    double tileSizeCalc;
    if (availableW <= 0 || availableH <= 0) {
      tileSizeCalc = 64.0;
    } else {
      tileSizeCalc = min(availableW / config.cols, availableH / config.rows);
    }
    Tile.tileSize = tileSizeCalc.clamp(32.0, 128.0);

    // 移除旧的board
    final oldBoard = board;
    if (oldBoard != null && children.contains(oldBoard)) {
      remove(oldBoard);
    }

    board = Board(
      rows: config.rows,
      cols: config.cols,
      levelConfig: config,
      onScore: _addScore,
      onLock: _lock,
      onUnlock: _unlock,
    );
    add(board!);
    board!.position = (size - board!.size) / 2;
    boardNotifier.value = board; // 通知 board 已创建
  }

  void _onLevelChanged() {
    scoreNotifier.value = levelManager.currentScore;

    // 检查游戏结束
    if (levelManager.isGameOver) {
      if (levelManager.isVictory) {
        _showVictory();
      } else {
        _showGameOver();
      }
    }
  }

  void _showVictory() {
    // TODO: 显示胜利对话框
    Future.delayed(const Duration(seconds: 2), () {
      levelManager.nextLevel();
      _initializeBoard();
    });
  }

  void _showGameOver() {
    // TODO: 显示失败对话框
  }

  void restartLevel() {
    levelManager.restartLevel();
    _initializeBoard();
  }

  void _addScore(int delta) {
    scoreNotifier.value += delta;
    levelManager.addScore(delta);
  }

  void _lock() => _isProcessing = true;
  void _unlock() => _isProcessing = false;
  bool get isBusy => _isProcessing;
}
