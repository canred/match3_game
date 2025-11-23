import 'dart:async';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:chewie/chewie.dart';
import 'game/match3_game.dart';
import 'game/board.dart';

void main() {
  runApp(const Match3App());
}

class Match3App extends StatelessWidget {
  const Match3App({super.key});

  @override
  Widget build(BuildContext context) {
    final game = Match3Game();
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFFFF6B9D), // 亮粉色
                Color(0xFFFFC3E1), // 淡粉色
                Color(0xFFFFD4F0), // 非常淡的粉色
                Color(0xFFFFE5F5), // 几乎白色的粉
              ],
            ),
          ),
          child: SafeArea(
            child: Column(
              children: [
                // 顶部信息栏：分数和资讯
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Color(0xFFFF1493), // 深粉红
                        Color(0xFFFF69B4), // 热粉色
                      ],
                    ),
                    borderRadius:
                        BorderRadius.vertical(bottom: Radius.circular(20)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // 关卡和分数
                      Expanded(
                        child: ListenableBuilder(
                          listenable: game.levelManager,
                          builder: (context, _) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Level ${game.levelManager.currentLevel}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                ValueListenableBuilder<int>(
                                  valueListenable: game.scoreNotifier,
                                  builder: (_, score, __) => Text(
                                    'Score: $score / ${game.levelManager.levelConfig?.targetScore ?? 0}',
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                      // 剩余步数
                      ListenableBuilder(
                        listenable: game.levelManager,
                        builder: (context, _) {
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.touch_app,
                                  color: Colors.white,
                                  size: 20,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '${game.levelManager.movesRemaining}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),

                // 动画显示区域（视频播放器）
                const AnimationDisplayArea(),

                // 游戏区域
                Expanded(
                  child: Center(
                    child: GestureDetector(
                      onPanStart: (details) {
                        final board = game.board;
                        if (board == null) return;
                        final boardPos = board.position;
                        final localPos = Offset(
                          details.localPosition.dx - boardPos.x,
                          details.localPosition.dy - boardPos.y,
                        );
                        board.handleDragStart(localPos);
                      },
                      onPanUpdate: (details) {
                        game.board?.handleDragUpdate(details.delta);
                      },
                      onPanEnd: (_) {
                        game.board?.handleDragEnd();
                      },
                      onPanCancel: () {
                        game.board?.handleDragCancel();
                      },
                      child: GameWidget(game: game),
                    ),
                  ),
                ),

                // 底部大招区
                Container(
                  height: 100,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0xFFFF69B4), // 热粉色
                        Color(0xFFFF1493), // 深粉红
                      ],
                    ),
                    borderRadius:
                        BorderRadius.vertical(top: Radius.circular(20)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.3),
                        blurRadius: 8,
                        offset: const Offset(0, -2),
                      ),
                    ],
                  ),
                  child: ValueListenableBuilder<Board?>(
                    valueListenable: game.boardNotifier,
                    builder: (context, board, _) {
                      if (board == null) {
                        return const Center(
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        );
                      }
                      return AnimatedBuilder(
                        animation: board,
                        builder: (context, _) {
                          final charges = board.superPowerCharges;

                          // 5种大招的配置
                          final superPowers = [
                            {
                              'icon': Icons.palette,
                              'name': '彩色炸弹',
                              'color': Colors.orange,
                            },
                            {
                              'icon': Icons.swap_horiz,
                              'name': '横向清除',
                              'color': Colors.blue,
                            },
                            {
                              'icon': Icons.swap_vert,
                              'name': '纵向清除',
                              'color': Colors.green,
                            },
                            {
                              'icon': Icons.shuffle,
                              'name': '洗牌',
                              'color': Colors.cyan,
                            },
                            {
                              'icon': Icons.flash_on,
                              'name': '超级炸弹',
                              'color': Colors.red,
                            },
                          ];

                          return Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: List.generate(5, (index) {
                              final charge = charges[index];
                              final isActive = charge > 0;
                              final isSelected =
                                  board.activeSuperPower == index;
                              final config = superPowers[index];

                              return GestureDetector(
                                onTap: isActive
                                    ? () {
                                        board.activateSuperPower(index);
                                      }
                                    : null,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 56,
                                      height: 56,
                                      decoration: BoxDecoration(
                                        gradient: isActive
                                            ? LinearGradient(
                                                colors: [
                                                  config['color'] as Color,
                                                  (config['color'] as Color)
                                                      .withOpacity(0.6),
                                                ],
                                              )
                                            : null,
                                        color: isActive
                                            ? null
                                            : Colors.white.withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: isSelected
                                              ? Colors.yellow
                                              : (isActive
                                                  ? Colors.white
                                                  : Colors.white
                                                      .withOpacity(0.3)),
                                          width: isSelected ? 3 : 2,
                                        ),
                                        boxShadow: isActive
                                            ? [
                                                BoxShadow(
                                                  color:
                                                      (config['color'] as Color)
                                                          .withOpacity(0.5),
                                                  blurRadius:
                                                      isSelected ? 15 : 10,
                                                  spreadRadius:
                                                      isSelected ? 4 : 2,
                                                ),
                                              ]
                                            : null,
                                      ),
                                      child: Stack(
                                        children: [
                                          Center(
                                            child: Icon(
                                              config['icon'] as IconData,
                                              color: isActive
                                                  ? Colors.white
                                                  : Colors.white
                                                      .withOpacity(0.3),
                                              size: 28,
                                            ),
                                          ),
                                          if (isSelected)
                                            Positioned.fill(
                                              child: Container(
                                                decoration: BoxDecoration(
                                                  color: Colors.yellow
                                                      .withOpacity(0.2),
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                ),
                                              ),
                                            ),
                                          if (isActive && charge > 1)
                                            Positioned(
                                              top: 2,
                                              right: 2,
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.all(4),
                                                decoration: const BoxDecoration(
                                                  color: Colors.red,
                                                  shape: BoxShape.circle,
                                                ),
                                                child: Text(
                                                  '$charge',
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      config['name'] as String,
                                      style: TextStyle(
                                        color: isActive
                                            ? Colors.white
                                            : Colors.white.withOpacity(0.3),
                                        fontSize: 9,
                                        fontWeight: FontWeight.bold,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              );
                            }),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// 动画显示区域组件 - 三层视频系统
class AnimationDisplayArea extends StatefulWidget {
  const AnimationDisplayArea({super.key});

  @override
  State<AnimationDisplayArea> createState() => _AnimationDisplayAreaState();
}

class _AnimationDisplayAreaState extends State<AnimationDisplayArea>
    with TickerProviderStateMixin {
  // 第1层视频
  VideoPlayerController? _video1Controller;
  ChewieController? _chewie1Controller;
  bool _video1Initialized = false;

  // 第2层视频
  VideoPlayerController? _video2Controller;
  ChewieController? _chewie2Controller;
  bool _video2Initialized = false;

  // 第3层（预留给强制动画）
  bool _showLayer3 = false;

  // 透明度动画控制器
  late AnimationController _fadeController;
  late Animation<double> _layer1Opacity;
  late Animation<double> _layer2Opacity;

  // 当前活跃层（1或2）
  int _currentActiveLayer = 1;

  // 切换定时器
  Timer? _switchTimer;

  @override
  void initState() {
    super.initState();
    _initializeFadeAnimation();
    _initializeVideos();
    _startLayerSwitchTimer();
  }

  void _initializeFadeAnimation() {
    _fadeController = AnimationController(
      duration: const Duration(seconds: 10), // 10秒淡入淡出
      vsync: this,
    );

    // 第1层透明度：根据当前活跃层决定
    _layer1Opacity = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeInOut),
    );

    // 第2层透明度：根据当前活跃层决定
    _layer2Opacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeInOut),
    );
  }

  Future<void> _initializeVideos() async {
    // 初始化第1层视频
    final video1 = VideoPlayerController.networkUrl(
      Uri.parse(
        'https://video-previews.elements.envatousercontent.com/0e90c7fb-9b7f-4af5-9b4f-69c3dfffa146/watermarked_preview/watermarked_preview.mp4',
      ),
    );

    await video1.initialize();
    video1.setLooping(true);
    video1.setVolume(0.0);

    final chewie1 = ChewieController(
      videoPlayerController: video1,
      autoPlay: true,
      looping: true,
      showControls: false,
      aspectRatio: video1.value.aspectRatio,
      autoInitialize: true,
    );

    setState(() {
      _video1Controller = video1;
      _chewie1Controller = chewie1;
      _video1Initialized = true;
    });

    // 初始化第2层视频
    final video2 = VideoPlayerController.networkUrl(
      Uri.parse(
        'https://assets.mixkit.co/videos/32910/32910-720.mp4',
      ),
    );

    await video2.initialize();
    video2.setLooping(true);
    video2.setVolume(0.0);

    final chewie2 = ChewieController(
      videoPlayerController: video2,
      autoPlay: true,
      looping: true,
      showControls: false,
      aspectRatio: video2.value.aspectRatio,
      autoInitialize: true,
    );

    setState(() {
      _video2Controller = video2;
      _chewie2Controller = chewie2;
      _video2Initialized = true;
    });
  }

  void _startLayerSwitchTimer() {
    _switchTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
      _switchLayers();
    });
  }

  void _switchLayers() {
    setState(() {
      if (_currentActiveLayer == 1) {
        // 从第1层切换到第2层
        _currentActiveLayer = 2;
      } else {
        // 从第2层切换到第1层
        _currentActiveLayer = 1;
      }
    });

    // 重置并开始淡入淡出动画
    _fadeController.reset();
    _fadeController.forward();
  }

  // 公开方法：显示第3层强制动画
  void showForceAnimation() {
    setState(() {
      _showLayer3 = true;
    });
  }

  // 公开方法：隐藏第3层
  void hideForceAnimation() {
    setState(() {
      _showLayer3 = false;
    });
  }

  @override
  void dispose() {
    _switchTimer?.cancel();
    _fadeController.dispose();
    _chewie1Controller?.dispose();
    _video1Controller?.dispose();
    _chewie2Controller?.dispose();
    _video2Controller?.dispose();
    super.dispose();
  }

  Widget _buildVideoLayer(
    VideoPlayerController controller,
    ChewieController? chewieController,
    bool isInitialized,
    Animation<double> opacityAnimation,
  ) {
    if (!isInitialized || chewieController == null) {
      return const SizedBox.shrink();
    }

    return AnimatedBuilder(
      animation: opacityAnimation,
      builder: (context, child) {
        return Opacity(
          opacity: opacityAnimation.value,
          child: child,
        );
      },
      child: ClipRect(
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: controller.value.size.width,
            height: controller.value.size.height,
            child: Chewie(controller: chewieController),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 150, // 减小高度以避免布局溢出
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Color(0xFFFF1493),
            Color(0xFFFF69B4),
          ],
        ),
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.deepPurple.withOpacity(0.3),
            blurRadius: 10,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // 第1层视频 - 始终渲染
          if (_video1Controller != null)
            _buildVideoLayer(
              _video1Controller!,
              _chewie1Controller,
              _video1Initialized,
              _currentActiveLayer == 1
                  ? (_fadeController.isAnimating
                      ? _layer1Opacity
                      : AlwaysStoppedAnimation(1.0))
                  : (_fadeController.isAnimating
                      ? _layer2Opacity
                      : AlwaysStoppedAnimation(0.0)),
            ),

          // 第2层视频 - 始终渲染
          if (_video2Controller != null)
            _buildVideoLayer(
              _video2Controller!,
              _chewie2Controller,
              _video2Initialized,
              _currentActiveLayer == 2
                  ? (_fadeController.isAnimating
                      ? _layer1Opacity
                      : AlwaysStoppedAnimation(1.0))
                  : (_fadeController.isAnimating
                      ? _layer2Opacity
                      : AlwaysStoppedAnimation(0.0)),
            ),

          // 第3层：强制动画层（预留）
          if (_showLayer3)
            Container(
              color: Colors.transparent,
              child: const Center(
                child: Text(
                  '第3层强制动画',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    shadows: [
                      Shadow(
                        blurRadius: 10,
                        color: Colors.black,
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // 加载指示器
          if (!_video1Initialized && !_video2Initialized)
            const Center(
              child: CircularProgressIndicator(
                color: Colors.white,
                strokeWidth: 3,
              ),
            ),
        ],
      ),
    );
  }
}
