import 'level_config.dart';

/// JSON 关卡配置示例
/// 可以从文件或网络加载关卡配置

class LevelJsonExample {
  /// 示例：从 JSON 格式加载关卡
  static const String level1Json = '''
{
  "levelNumber": 1,
  "rows": 6,
  "cols": 6,
  "targetScore": 1000,
  "maxMoves": 20,
  "difficulty": "easy",
  "availableTiles": ["normal"],
  "gridLayout": [
    ["N", "N", "N", "N", "N", "N"],
    ["N", "N", "N", "N", "N", "N"],
    ["N", "N", "N", "N", "N", "N"],
    ["N", "N", "N", "N", "N", "N"],
    ["N", "N", "N", "N", "N", "N"],
    ["N", "N", "N", "N", "N", "N"]
  ],
  "objectives": [
    {
      "type": "score",
      "target": 1000
    }
  ]
}
''';

  /// 示例：带障碍物的关卡
  static const String level2Json = '''
{
  "levelNumber": 2,
  "rows": 7,
  "cols": 7,
  "targetScore": 1500,
  "maxMoves": 25,
  "difficulty": "normal",
  "availableTiles": ["normal"],
  "gridLayout": [
    ["N", "N", "N", "N", "N", "N", "N"],
    ["N", "N", "N", "N", "N", "N", "N"],
    ["N", "N", "S", "S", "S", "N", "N"],
    ["N", "N", "S", "S", "S", "N", "N"],
    ["N", "N", "S", "S", "S", "N", "N"],
    ["N", "N", "N", "N", "N", "N", "N"],
    ["N", "N", "N", "N", "N", "N", "N"]
  ],
  "objectives": [
    {
      "type": "score",
      "target": 1500
    }
  ]
}
''';

  /// 示例：复杂关卡配置
  static const String complexLevelJson = '''
{
  "levelNumber": 10,
  "rows": 8,
  "cols": 8,
  "targetScore": 5000,
  "maxMoves": 40,
  "difficulty": "hard",
  "availableTiles": ["normal", "special", "powerUp"],
  "gridLayout": [
    ["N", "N", "N", null, null, "N", "N", "N"],
    ["N", "I", "I", "I", "I", "I", "I", "N"],
    ["N", "I", "B", "N", "N", "B", "I", "N"],
    [null, "I", "N", "S", "S", "N", "I", null],
    [null, "I", "N", "S", "S", "N", "I", null],
    ["N", "I", "B", "N", "N", "B", "I", "N"],
    ["N", "I", "I", "I", "I", "I", "I", "N"],
    ["N", "N", "N", null, null, "N", "N", "N"]
  ],
  "objectives": [
    {
      "type": "score",
      "target": 5000
    },
    {
      "type": "clearColor",
      "target": 30,
      "colorIndex": 0
    },
    {
      "type": "clearObstacles",
      "target": 10
    }
  ],
  "specialRules": {
    "bombRadius": 2,
    "iceRequiredHits": 2,
    "portalPairs": [
      [[2, 2], [6, 6]],
      [[2, 5], [6, 1]]
    ]
  }
}
''';

  /// 格子类型代码说明：
  /// N - Normal (普通格子)
  /// S - Stone (石头障碍)
  /// I - Ice (冰冻格子)
  /// B - Bomb (炸弹)
  /// P - Portal (传送门)
  /// L - Lock (锁定格子)
  /// null - 空格（不可用）

  /// 解析函数示例（需要 dart:convert）
  static String getParseExample() {
    return '''
import 'dart:convert';

LevelConfig parseLevelFromJson(String jsonString) {
  final Map<String, dynamic> data = jsonDecode(jsonString);
  
  // 解析网格布局
  List<List<CellConfig?>> parseGridLayout(List<dynamic> layout) {
    return layout.map((row) {
      return (row as List).map((cell) {
        if (cell == null) return null;
        return _parseCellConfig(cell as String);
      }).toList();
    }).toList();
  }
  
  return LevelConfig(
    levelNumber: data['levelNumber'],
    rows: data['rows'],
    cols: data['cols'],
    targetScore: data['targetScore'],
    maxMoves: data['maxMoves'],
    availableTiles: _parseTileTypes(data['availableTiles']),
    gridLayout: parseGridLayout(data['gridLayout']),
    objectives: _parseObjectives(data['objectives']),
    difficulty: _parseDifficulty(data['difficulty']),
  );
}

CellConfig _parseCellConfig(String code) {
  switch (code) {
    case 'N':
      return const CellConfig(type: CellType.normal);
    case 'S':
      return const CellConfig(type: CellType.stone, canMove: false, canMatch: false);
    case 'I':
      return const CellConfig(type: CellType.ice);
    case 'B':
      return const CellConfig(type: CellType.bomb);
    case 'P':
      return const CellConfig(type: CellType.portal);
    case 'L':
      return const CellConfig(type: CellType.lock);
    default:
      return const CellConfig(type: CellType.normal);
  }
}
''';
  }
}
