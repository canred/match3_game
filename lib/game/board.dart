import 'dart:math';
import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/effects.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';
import 'tile.dart';
import 'level_config.dart';
import 'match3_game.dart';

class Board extends PositionComponent with TapCallbacks, ChangeNotifier {
  Board({
    required this.rows,
    required this.cols,
    required this.onScore,
    required this.onLock,
    required this.onUnlock,
    this.levelConfig,
  }) {
    size = Vector2(cols * Tile.tileSize, rows * Tile.tileSize);
  }

  final int rows;
  final int cols;
  final LevelConfig? levelConfig;
  final void Function(int) onScore;
  final VoidCallback onLock;
  final VoidCallback onUnlock;
  final _rand = Random();

  // 当前关卡可用的颜色数量
  late int _availableColors;

  // 跟踪组件是否已销毁
  bool _disposed = false;

  // 音效播放器 - 使用 AudioCache 支持并发播放
  final List<AudioPlayer> _audioPlayers = [];

  late List<List<Tile>> grid;
  Tile? firstSelected;
  Tile? dragStartTile;
  bool _dragSwapTriggered = false;
  Vector2? _dragOriginTilePos; // 保存拖拽开始时方块原始像素位置
  Tile? _dragCandidateTile; // 当前潜在交换目标高亮
  Vector2 _dragTotalDelta = Vector2.zero();

  // Combo 系统
  int _currentCombo = 0;
  double _comboMultiplier = 1.0;

  // 大招系统 - 5种不同的特殊技能
  final List<int> _superPowerCharges = [0, 0, 0, 0, 0]; // 5个大招的次数
  int? _activeSuperPower; // 当前激活的大招索引（null表示未激活）

  // 公开的 getters
  int get currentCombo => _currentCombo;
  double get comboMultiplier => _comboMultiplier;
  List<int> get superPowerCharges => List.unmodifiable(_superPowerCharges);
  int? get activeSuperPower => _activeSuperPower;

  @override
  Future<void> onLoad() async {
    await super.onLoad();

    // 根据关卡配置设置可用颜色数量
    if (levelConfig != null) {
      final levelNum = levelConfig!.levelNumber;
      if (levelNum <= 10) {
        _availableColors = 3;
      } else if (levelNum <= 25) {
        _availableColors = 4;
      } else if (levelNum <= 40) {
        _availableColors = 5;
      } else {
        _availableColors = 6;
      }
    } else {
      _availableColors = 6; // 默认全部颜色
    }

    _generateInitial();
    _resolveInitialMatches();
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);

    // 绘制网格线作为底层
    final linePaint = Paint()
      ..color = Colors.grey.withValues(alpha: 0.3)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    // 绘制垂直线
    for (int i = 0; i <= cols; i++) {
      final x = i * Tile.tileSize;
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, rows * Tile.tileSize),
        linePaint,
      );
    }

    // 绘制水平线
    for (int i = 0; i <= rows; i++) {
      final y = i * Tile.tileSize;
      canvas.drawLine(
        Offset(0, y),
        Offset(cols * Tile.tileSize, y),
        linePaint,
      );
    }
  }

  void _generateInitial() {
    grid = List.generate(
      rows,
      (r) => List.generate(cols, (c) => _newTile(r, c)),
    );
    for (final row in grid) {
      for (final tile in row) {
        add(
          tile
            ..position = Vector2(
              tile.col * Tile.tileSize,
              tile.row * Tile.tileSize,
            ),
        );
      }
    }
  }

  Tile _newTile(int r, int c) =>
      Tile(row: r, col: c, colorIndex: _rand.nextInt(_availableColors));

  // Avoid starting board with existing matches (simple re-roll approach)
  void _resolveInitialMatches() {
    bool changed;
    do {
      changed = false;
      final matches = _findMatches();
      if (matches.isNotEmpty) {
        for (final pos in matches) {
          final tile = grid[pos.$1][pos.$2];
          tile.colorIndex = _rerollColorExcept(tile.colorIndex);
        }
        changed = true;
      }
    } while (changed);
  }

  int _rerollColorExcept(int exclude) {
    int v;
    do {
      v = _rand.nextInt(_availableColors);
    } while (v == exclude);
    return v;
  }

  @override
  void onTapDown(TapDownEvent event) {
    // event.localPosition already gives coordinates local to this Board component.
    // Subtracting `position` caused a double offset and tile mis-selection.
    final local = event.localPosition;
    final c = (local.x / Tile.tileSize).floor();
    final r = (local.y / Tile.tileSize).floor();
    if (r < 0 || c < 0 || r >= rows || c >= cols) return;
    final tapped = grid[r][c];

    // 如果有激活的大招，执行大招并取消激活状态
    if (_activeSuperPower != null) {
      _executeSuperPowerOnTile(_activeSuperPower!, r, c);
      _activeSuperPower = null;
      _safeNotifyListeners();
      return;
    }

    // 正常的选择逻辑
    if (firstSelected == null) {
      firstSelected = tapped;
      tapped.setSelected(true); // 显示选择反馈
      HapticFeedback.selectionClick(); // 触觉反馈
    } else if (firstSelected == tapped) {
      firstSelected!.setSelected(false); // 取消选择
      firstSelected = null; // deselect
    } else {
      firstSelected!.setSelected(false); // 清除之前的选择
      _attemptSwap(firstSelected!, tapped);
      firstSelected = null;
    }
  }

  // ---- Drag-based swapping (called from Flutter GestureDetector) ----
  void handleDragStart(Offset localPosition) {
    if (dragStartTile != null || _dragSwapTriggered) return;
    final c = (localPosition.dx / Tile.tileSize).floor();
    final r = (localPosition.dy / Tile.tileSize).floor();
    if (r < 0 || c < 0 || r >= rows || c >= cols) return;
    dragStartTile = grid[r][c];
    dragStartTile!.highlighted = true;
    _dragSwapTriggered = false;
    _dragOriginTilePos = dragStartTile!.position.clone();
    _dragTotalDelta.setValues(0, 0);
  }

  void handleDragUpdate(Offset deltaOffset) {
    if (dragStartTile == null || _dragSwapTriggered) return;
    // 使用 Flutter GestureDetector 提供的 delta 作为本帧位移增量
    final Vector2 step = Vector2(deltaOffset.dx, deltaOffset.dy);
    _dragTotalDelta += step;

    // 只保留主轴分量（水平或垂直）
    final isHorizontal = _dragTotalDelta.x.abs() > _dragTotalDelta.y.abs();
    Vector2 delta = Vector2.zero();
    if (isHorizontal) {
      delta.x = _dragTotalDelta.x;
    } else {
      delta.y = _dragTotalDelta.y;
    }
    // 更新拖拽中的方块位置
    _updateDraggedTileVisual(delta);
    // 方向预判 & 候选高亮（根据累积主轴位移）- 提高阈值避免误触
    if (delta.length >= Tile.tileSize * 0.2) {
      int candRow = dragStartTile!.row;
      int candCol = dragStartTile!.col;
      if (delta.x.abs() > delta.y.abs()) {
        candCol += delta.x > 0 ? 1 : -1;
      } else {
        candRow += delta.y > 0 ? 1 : -1;
      }
      if (candRow >= 0 && candCol >= 0 && candRow < rows && candCol < cols) {
        final candidate = grid[candRow][candCol];
        if (_dragCandidateTile != candidate) {
          if (_dragCandidateTile != null) {
            _dragCandidateTile!.candidateHighlighted = false;
          }
          _dragCandidateTile = candidate;
          _dragCandidateTile!.candidateHighlighted = true;
        }
      } else {
        // 越界取消候选
        if (_dragCandidateTile != null) {
          _dragCandidateTile!.candidateHighlighted = false;
          _dragCandidateTile = null;
        }
      }
    } else {
      // 移动太小，取消候选高亮
      if (_dragCandidateTile != null) {
        _dragCandidateTile!.candidateHighlighted = false;
        _dragCandidateTile = null;
      }
    }

    // 累积位移未超过约 1/3 格子就不交换 - 提高阈值让交换更稳定
    if (delta.length < Tile.tileSize * 0.35) return;
    int targetRow = dragStartTile!.row;
    int targetCol = dragStartTile!.col;
    if (delta.x.abs() > delta.y.abs()) {
      targetCol += delta.x > 0 ? 1 : -1;
    } else {
      targetRow += delta.y > 0 ? 1 : -1;
    }
    if (targetRow < 0 ||
        targetCol < 0 ||
        targetRow >= rows ||
        targetCol >= cols) return;
    final targetTile = grid[targetRow][targetCol];
    _dragSwapTriggered = true;
    dragStartTile!.highlighted = false;
    if (_dragCandidateTile != null) {
      _dragCandidateTile!.candidateHighlighted = false;
      _dragCandidateTile = null;
    }
    final origin = dragStartTile!;
    dragStartTile = null;
    HapticFeedback.selectionClick();
    _attemptSwap(origin, targetTile);
    _dragOriginTilePos = null; // 已经触发交换无需复位
  }

  void handleDragEnd() {
    if (dragStartTile != null) {
      dragStartTile!.highlighted = false;

      // 清除所有移动效果
      dragStartTile!.children
          .whereType<MoveEffect>()
          .toList()
          .forEach((effect) => dragStartTile!.remove(effect));

      // 强制重置到正确的网格位置
      dragStartTile!.position = Vector2(
        dragStartTile!.col * Tile.tileSize,
        dragStartTile!.row * Tile.tileSize,
      );
    }
    if (_dragCandidateTile != null) {
      _dragCandidateTile!.candidateHighlighted = false;

      // 清除候选目标的移动效果
      _dragCandidateTile!.children
          .whereType<MoveEffect>()
          .toList()
          .forEach((effect) => _dragCandidateTile!.remove(effect));

      // 强制重置到正确的网格位置
      _dragCandidateTile!.position = Vector2(
        _dragCandidateTile!.col * Tile.tileSize,
        _dragCandidateTile!.row * Tile.tileSize,
      );

      _dragCandidateTile = null;
    }
    dragStartTile = null;
    _dragSwapTriggered = false;
    _dragOriginTilePos = null;
    _dragTotalDelta.setValues(0, 0);
  }

  void handleDragCancel() {
    if (dragStartTile != null) {
      dragStartTile!.highlighted = false;

      // 清除所有移动效果
      dragStartTile!.children
          .whereType<MoveEffect>()
          .toList()
          .forEach((effect) => dragStartTile!.remove(effect));

      // 强制重置到正确的网格位置
      dragStartTile!.position = Vector2(
        dragStartTile!.col * Tile.tileSize,
        dragStartTile!.row * Tile.tileSize,
      );
    }
    if (_dragCandidateTile != null) {
      _dragCandidateTile!.candidateHighlighted = false;

      // 清除候选目标的移动效果
      _dragCandidateTile!.children
          .whereType<MoveEffect>()
          .toList()
          .forEach((effect) => _dragCandidateTile!.remove(effect));

      // 强制重置到正确的网格位置
      _dragCandidateTile!.position = Vector2(
        _dragCandidateTile!.col * Tile.tileSize,
        _dragCandidateTile!.row * Tile.tileSize,
      );

      _dragCandidateTile = null;
    }
    dragStartTile = null;
    _dragSwapTriggered = false;
    _dragOriginTilePos = null;
    _dragTotalDelta.setValues(0, 0);
  }

  void _updateDraggedTileVisual(Vector2 delta) {
    if (dragStartTile == null || _dragOriginTilePos == null) return;
    // 只沿主轴移动并限制最大距离以保持临近格子范围
    Vector2 offset = delta.clone();
    if (offset.x.abs() > offset.y.abs()) {
      offset.y = 0;
      offset.x = offset.x.clamp(-Tile.tileSize * 0.9, Tile.tileSize * 0.9);
    } else {
      offset.x = 0;
      offset.y = offset.y.clamp(-Tile.tileSize * 0.9, Tile.tileSize * 0.9);
    }
    dragStartTile!.position = _dragOriginTilePos! + offset;
  }

  Future<void> _attemptSwap(Tile a, Tile b) async {
    if ((a.row - b.row).abs() + (a.col - b.col).abs() != 1)
      return; // only adjacent
    onLock();

    // 增加移动计数（通过回调传递给game）
    _incrementMove();

    _swapTilesData(a, b);
    await _animateSwap(a, b);
    final matches = _findMatches();
    if (matches.isEmpty) {
      // revert
      _swapTilesData(a, b);
      await _animateSwap(a, b);
      onUnlock();
      return;
    }
    await _handleMatches(matches);
    onUnlock();
  }

  void _incrementMove() {
    // 通过parent获取game实例并增加移动数
    final game = parent;
    if (game != null && game is Match3Game) {
      game.levelManager.incrementMoves();
    }
  }

  Future<void> _animateSwap(Tile a, Tile b) async {
    // After _swapTilesData row/col already exchanged; animate movement to new grid coordinates.
    final targetA = Vector2(a.col * Tile.tileSize, a.row * Tile.tileSize);
    final targetB = Vector2(b.col * Tile.tileSize, b.row * Tile.tileSize);

    // 清除所有现有的移动效果
    a.children
        .whereType<MoveEffect>()
        .toList()
        .forEach((effect) => a.remove(effect));
    b.children
        .whereType<MoveEffect>()
        .toList()
        .forEach((effect) => b.remove(effect));

    a.add(MoveEffect.to(
        targetA, EffectController(duration: 0.18, curve: Curves.easeInOut)));
    b.add(MoveEffect.to(
        targetB, EffectController(duration: 0.18, curve: Curves.easeInOut)));
    await Future.delayed(const Duration(milliseconds: 190));

    // 确保位置完全同步
    a.position = targetA;
    b.position = targetB;
  }

  void _swapTilesData(Tile a, Tile b) {
    final tempRow = a.row, tempCol = a.col;
    a.row = b.row;
    a.col = b.col;
    b.row = tempRow;
    b.col = tempCol;
    grid[a.row][a.col] = a;
    grid[b.row][b.col] = b;
  }

  List<(int, int)> _findMatches() {
    final matches = <(int, int)>[];
    final specialMatches = <(int, int), SpecialType>{}; // 记录应该生成的特殊方块

    // Horizontal - 检测横向匹配
    for (int r = 0; r < rows; r++) {
      int streak = 1;
      int startCol = 0;
      for (int c = 1; c <= cols; c++) {
        final shouldContinue = c < cols &&
            grid[r][c].colorIndex == grid[r][c - 1].colorIndex &&
            grid[r][c].specialType == SpecialType.none &&
            grid[r][c - 1].specialType == SpecialType.none;

        if (shouldContinue) {
          streak++;
        } else {
          if (streak >= 3) {
            final positions = <(int, int)>[];
            for (int k = startCol; k < startCol + streak; k++) {
              positions.add((r, k));
              matches.add((r, k));
            }
            // 生成特殊方块逻辑
            _markSpecialTile(positions, true, specialMatches);
          }
          streak = 1;
          startCol = c;
        }
      }
    }

    // Vertical - 检测纵向匹配
    for (int c = 0; c < cols; c++) {
      int streak = 1;
      int startRow = 0;
      for (int r = 1; r <= rows; r++) {
        final shouldContinue = r < rows &&
            grid[r][c].colorIndex == grid[r - 1][c].colorIndex &&
            grid[r][c].specialType == SpecialType.none &&
            grid[r - 1][c].specialType == SpecialType.none;

        if (shouldContinue) {
          streak++;
        } else {
          if (streak >= 3) {
            final positions = <(int, int)>[];
            for (int k = startRow; k < startRow + streak; k++) {
              positions.add((k, c));
              matches.add((k, c));
            }
            // 生成特殊方块逻辑
            _markSpecialTile(positions, false, specialMatches);
          }
          streak = 1;
          startRow = r;
        }
      }
    }

    // 检测 L 和 T 形匹配
    _findLTShapes(matches, specialMatches);

    // 保存特殊方块信息以便后续生成
    _pendingSpecialTiles = specialMatches;

    return matches;
  }

  Map<(int, int), SpecialType> _pendingSpecialTiles = {};

  // 标记应该生成特殊方块的位置
  void _markSpecialTile(
    List<(int, int)> positions,
    bool isHorizontal,
    Map<(int, int), SpecialType> specialMatches,
  ) {
    if (positions.length >= 5) {
      // 5连或更多 -> 彩虹糖
      final centerPos = positions[positions.length ~/ 2];
      specialMatches[centerPos] = SpecialType.rainbow;

      // 随机充能一个大招（0-4）
      final randomPower = _rand.nextInt(5);
      _superPowerCharges[randomPower]++;
      _safeNotifyListeners();
    } else if (positions.length == 4) {
      // 4连 -> 横向或纵向消除
      final centerPos = positions[positions.length ~/ 2];
      specialMatches[centerPos] =
          isHorizontal ? SpecialType.horizontal : SpecialType.vertical;
    }
  }

  // 检测 L 和 T 形状
  void _findLTShapes(
    List<(int, int)> matches,
    Map<(int, int), SpecialType> specialMatches,
  ) {
    final matchSet = matches.toSet();

    // 遍历所有匹配的方块，寻找交叉点
    for (final pos in matchSet) {
      final r = pos.$1;
      final c = pos.$2;

      // 检查是否是横竖交叉的中心点
      int horizontalCount = 1;
      int verticalCount = 1;

      // 向左右扩展
      int left = c - 1;
      while (left >= 0 && matchSet.contains((r, left))) {
        horizontalCount++;
        left--;
      }
      int right = c + 1;
      while (right < cols && matchSet.contains((r, right))) {
        horizontalCount++;
        right++;
      }

      // 向上下扩展
      int up = r - 1;
      while (up >= 0 && matchSet.contains((up, c))) {
        verticalCount++;
        up--;
      }
      int down = r + 1;
      while (down < rows && matchSet.contains((down, c))) {
        verticalCount++;
        down++;
      }

      // 如果横向和纵向都至少有3个，就是 L 或 T 形
      if (horizontalCount >= 3 && verticalCount >= 3) {
        specialMatches[pos] = SpecialType.bomb;
      }
    }
  }

  Future<void> _handleMatches(List<(int, int)> matches) async {
    if (matches.isEmpty) {
      // 没有匹配，重置 Combo
      _currentCombo = 0;
      _comboMultiplier = 1.0;
      _safeNotifyListeners();
      return;
    }

    // 增加 Combo
    _currentCombo++;
    _comboMultiplier = 1.0 + (_currentCombo - 1) * 0.5; // 每次连锁 +50% 分数
    _safeNotifyListeners();

    final unique = matches.toSet();

    // 处理特殊方块触发效果
    final additionalMatches = <(int, int)>{};
    for (final pos in unique) {
      final tile = grid[pos.$1][pos.$2];
      if (tile.specialType != SpecialType.none) {
        // 触发特殊方块效果
        final triggered = _triggerSpecialTile(tile);
        additionalMatches.addAll(triggered);
      }
    }

    // 合并额外触发的方块
    unique.addAll(additionalMatches);

    // 计算分数（带 Combo 加成）
    final baseScore = unique.length * 10;
    final finalScore = (baseScore * _comboMultiplier).round();
    onScore(finalScore);

    // 在生成新方块之前，保存要生成特殊方块的位置
    final specialTilesToCreate =
        Map<(int, int), SpecialType>.from(_pendingSpecialTiles);
    _pendingSpecialTiles.clear();

    // Mark & animate removal - 每个方块单独播放音效
    int index = 0;
    for (final pos in unique) {
      final tile = grid[pos.$1][pos.$2];
      _playBombSound(); // 每个方块播放一次音效

      // 异步启动动画但不等待，让音效快速连续播放
      tile.animateRemoval();

      // 短暂延迟让音效错开，创造"啵啵啵"效果
      if (index < unique.length - 1) {
        await Future.delayed(const Duration(milliseconds: 80));
      }
      index++;
    }

    // 等待所有动画完成
    await Future.delayed(const Duration(milliseconds: 200));

    // 真正移除方块组件（在 _removeAndCollapse 之前）
    for (final pos in unique) {
      final tile = grid[pos.$1][pos.$2];
      if (tile.parent != null) {
        remove(tile);
      }
    }

    await _removeAndCollapse(unique, specialTilesToCreate);
    _refill();

    // Chain reactions
    final next = _findMatches();
    if (next.isNotEmpty) {
      await _handleMatches(next);
    } else {
      // 连锁结束，显示 Combo 信息
      if (_currentCombo > 1) {
        _showComboEffect(_currentCombo);
      }
      _currentCombo = 0;
      _comboMultiplier = 1.0;
      _safeNotifyListeners();
    }
  }

  // 触发特殊方块效果，返回额外消除的方块位置
  Set<(int, int)> _triggerSpecialTile(Tile tile) {
    final result = <(int, int)>{};
    final r = tile.row;
    final c = tile.col;

    switch (tile.specialType) {
      case SpecialType.horizontal:
        // 消除整行
        for (int col = 0; col < cols; col++) {
          result.add((r, col));
        }
        break;

      case SpecialType.vertical:
        // 消除整列
        for (int row = 0; row < rows; row++) {
          result.add((row, c));
        }
        break;

      case SpecialType.bomb:
        // 消除 3x3 范围
        for (int dr = -1; dr <= 1; dr++) {
          for (int dc = -1; dc <= 1; dc++) {
            final nr = r + dr;
            final nc = c + dc;
            if (nr >= 0 && nr < rows && nc >= 0 && nc < cols) {
              result.add((nr, nc));
            }
          }
        }
        break;

      case SpecialType.rainbow:
        // 消除所有同颜色方块
        final targetColor = tile.colorIndex;
        for (int row = 0; row < rows; row++) {
          for (int col = 0; col < cols; col++) {
            if (grid[row][col].colorIndex == targetColor) {
              result.add((row, col));
            }
          }
        }
        break;

      case SpecialType.none:
        break;
    }

    return result;
  }

  // 显示 Combo 效果（可以后续添加UI显示）
  void _showComboEffect(int combo) {
    print(
        '🎉 Combo x$combo! Multiplier: ${_comboMultiplier.toStringAsFixed(1)}x');
    // TODO: 添加UI显示Combo特效
  }

  Future<void> _removeAndCollapse(
    Set<(int, int)> removed,
    Map<(int, int), SpecialType> specialTilesToCreate,
  ) async {
    // For each column process bottom-up
    for (int c = 0; c < cols; c++) {
      // 收集保留的方块（从下往上），跳过已被移除的
      final List<Tile> keepTiles = [];
      for (int r = rows - 1; r >= 0; r--) {
        if (!removed.contains((r, c))) {
          final tile = grid[r][c];
          // 只添加仍然有父组件的方块
          if (tile.parent != null) {
            keepTiles.add(tile);
          }
        }
      }

      // 从底部重新放置保留的方块
      int targetRow = rows - 1;
      for (final tile in keepTiles) {
        tile.row = targetRow;
        grid[targetRow][c] = tile;

        // 添加下落动画
        final targetPos = Vector2(
          c * Tile.tileSize,
          targetRow * Tile.tileSize,
        );

        // 清除旧的移动效果（安全检查）
        if (tile.parent != null) {
          tile.children.whereType<MoveEffect>().toList().forEach((effect) {
            if (effect.parent != null) {
              tile.remove(effect);
            }
          });

          tile.add(MoveEffect.to(
            targetPos,
            EffectController(duration: 0.2, curve: Curves.easeIn),
          ));
        }

        targetRow--;
      }

      // 在顶部生成新方块填充空位
      for (int r = targetRow; r >= 0; r--) {
        // 检查是否应该生成特殊方块
        final shouldBeSpecial = specialTilesToCreate[(r, c)];
        final newTile = shouldBeSpecial != null
            ? Tile(
                row: r,
                col: c,
                colorIndex: _rand.nextInt(Tile.palette.length),
                specialType: shouldBeSpecial,
              )
            : _newTile(r, c);

        grid[r][c] = newTile;

        // 新方块从上方掉落（初始位置在屏幕外）
        final startY = -(targetRow - r + 1) * Tile.tileSize;
        newTile.position = Vector2(c * Tile.tileSize, startY);
        add(newTile);

        final targetPos = Vector2(
          c * Tile.tileSize,
          r * Tile.tileSize,
        );
        newTile.add(MoveEffect.to(
          targetPos,
          EffectController(duration: 0.3, curve: Curves.bounceOut),
        ));
      }
    }

    // 等待下落动画完成
    await Future.delayed(const Duration(milliseconds: 350));
  }

  void _refill() {
    // Already refilled during collapse by adding new tiles.
  }

  // ============= 大招系统 =============

  /// 激活大招（点击底部大招按钮时调用）
  /// [powerIndex] 大招索引 0-4
  void activateSuperPower(int powerIndex) {
    if (powerIndex < 0 || powerIndex >= 5) return;
    if (_superPowerCharges[powerIndex] <= 0) return;

    // 如果点击的是已激活的大招，则取消激活
    if (_activeSuperPower == powerIndex) {
      _activeSuperPower = null;
    } else {
      _activeSuperPower = powerIndex;
    }
    _safeNotifyListeners();
  }

  /// 在指定方块位置执行大招
  void _executeSuperPowerOnTile(int powerIndex, int row, int col) async {
    if (powerIndex < 0 || powerIndex >= 5) return;
    if (_superPowerCharges[powerIndex] <= 0) return;

    // 消耗一次大招
    _superPowerCharges[powerIndex]--;
    _safeNotifyListeners();

    switch (powerIndex) {
      case 0:
        await _superPower1_ColorBomb(row, col);
        break;
      case 1:
        await _superPower2_RowClear(row);
        break;
      case 2:
        await _superPower3_ColumnClear(col);
        break;
      case 3:
        await _superPower4_Shuffle();
        break;
      case 4:
        await _superPower5_MegaBomb(row, col);
        break;
    }
  }

  /// 大招1: 彩色炸弹 - 消除指定方块颜色的所有方块
  Future<void> _superPower1_ColorBomb(int row, int col) async {
    print('🎨 大招1: 彩色炸弹！');

    // 使用点击方块的颜色
    final targetColor = grid[row][col].colorIndex;
    final toRemove = <(int, int)>{};

    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        if (grid[r][c].colorIndex == targetColor) {
          toRemove.add((r, c));
        }
      }
    }

    if (toRemove.isNotEmpty) {
      // 添加分数
      onScore(toRemove.length * 20);

      // 动画移除
      for (final pos in toRemove) {
        await grid[pos.$1][pos.$2].animateRemoval();
      }

      for (final pos in toRemove) {
        final tile = grid[pos.$1][pos.$2];
        if (tile.parent != null) remove(tile);
      }

      await _removeAndCollapse(toRemove, {});

      // 检查连锁
      final next = _findMatches();
      if (next.isNotEmpty) {
        await _handleMatches(next);
      }
    }
  }

  /// 大招2: 横向清除 - 清除点击方块所在的行及附近两行
  Future<void> _superPower2_RowClear(int targetRow) async {
    print('➡️ 大招2: 横向清除！');

    final rowsToClear = <int>{};
    // 清除目标行及上下各一行（共三行）
    for (int offset = -1; offset <= 1; offset++) {
      final r = targetRow + offset;
      if (r >= 0 && r < rows) {
        rowsToClear.add(r);
      }
    }

    final toRemove = <(int, int)>{};
    for (final r in rowsToClear) {
      for (int c = 0; c < cols; c++) {
        toRemove.add((r, c));
      }
    }

    if (toRemove.isNotEmpty) {
      onScore(toRemove.length * 15);

      for (final pos in toRemove) {
        await grid[pos.$1][pos.$2].animateRemoval();
      }

      for (final pos in toRemove) {
        final tile = grid[pos.$1][pos.$2];
        if (tile.parent != null) remove(tile);
      }

      await _removeAndCollapse(toRemove, {});

      final next = _findMatches();
      if (next.isNotEmpty) {
        await _handleMatches(next);
      }
    }
  }

  /// 大招3: 纵向清除 - 清除点击方块所在的列及附近两列
  Future<void> _superPower3_ColumnClear(int targetCol) async {
    print('⬇️ 大招3: 纵向清除！');

    final colsToClear = <int>{};
    // 清除目标列及左右各一列（共三列）
    for (int offset = -1; offset <= 1; offset++) {
      final c = targetCol + offset;
      if (c >= 0 && c < cols) {
        colsToClear.add(c);
      }
    }

    final toRemove = <(int, int)>{};
    for (final c in colsToClear) {
      for (int r = 0; r < rows; r++) {
        toRemove.add((r, c));
      }
    }

    if (toRemove.isNotEmpty) {
      onScore(toRemove.length * 15);

      for (final pos in toRemove) {
        await grid[pos.$1][pos.$2].animateRemoval();
      }

      for (final pos in toRemove) {
        final tile = grid[pos.$1][pos.$2];
        if (tile.parent != null) remove(tile);
      }

      await _removeAndCollapse(toRemove, {});

      final next = _findMatches();
      if (next.isNotEmpty) {
        await _handleMatches(next);
      }
    }
  }

  /// 大招4: 洗牌 - 随机重排所有方块
  Future<void> _superPower4_Shuffle() async {
    print('🔀 大招4: 洗牌！');

    // 收集所有颜色
    final colors = <int>[];
    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        colors.add(grid[r][c].colorIndex);
      }
    }

    // 打乱颜色
    colors.shuffle(_rand);

    // 重新分配
    int index = 0;
    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        grid[r][c].colorIndex = colors[index++];
      }
    }

    // 确保没有初始匹配
    _resolveInitialMatches();
  }

  /// 大招5: 超级炸弹 - 以点击方块为中心消除5x5范围
  Future<void> _superPower5_MegaBomb(int centerR, int centerC) async {
    print('💣 大招5: 超级炸弹！');

    final toRemove = <(int, int)>{};

    // 5x5 范围（以点击方块为中心）
    for (int dr = -2; dr <= 2; dr++) {
      for (int dc = -2; dc <= 2; dc++) {
        final r = centerR + dr;
        final c = centerC + dc;
        if (r >= 0 && r < rows && c >= 0 && c < cols) {
          toRemove.add((r, c));
        }
      }
    }

    if (toRemove.isNotEmpty) {
      onScore(toRemove.length * 25);

      for (final pos in toRemove) {
        await grid[pos.$1][pos.$2].animateRemoval();
      }

      for (final pos in toRemove) {
        final tile = grid[pos.$1][pos.$2];
        if (tile.parent != null) remove(tile);
      }

      await _removeAndCollapse(toRemove, {});

      final next = _findMatches();
      if (next.isNotEmpty) {
        await _handleMatches(next);
      }
    }
  }

  @override
  void onRemove() {
    _disposed = true;
    // 清理所有音频播放器
    for (final player in _audioPlayers) {
      player.dispose();
    }
    _audioPlayers.clear();
    dispose();
    super.onRemove();
  }

  // 安全地调用 notifyListeners
  void _safeNotifyListeners() {
    if (!_disposed && hasListeners) {
      notifyListeners();
    }
  }

  // 播放消除音效 - 每次创建新的播放器实现并发播放
  void _playBombSound() {
    final player = AudioPlayer();
    _audioPlayers.add(player);

    player.play(AssetSource('audio/bom_1.mp3'), volume: 0.5);

    // 播放完成后清理播放器
    player.onPlayerComplete.listen((_) {
      player.dispose();
      _audioPlayers.remove(player);
    });
  }
}
