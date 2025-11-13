import 'package:flutter/material.dart';
import 'dart:ui';
import '../../services/video.dart';
import '../../utils/tool/cx_tools.dart';
import '../../routes/route_name.dart';
import 'dart:convert';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'components/video_handle.dart';
import 'dart:async';
import 'package:fluttertoast/fluttertoast.dart';
import 'digital_human_manager.dart';
import '../../components/gradient_widget/gradient_widget.dart';
import '../../components/gradient_widget/gradient_presets.dart';
import 'package:flutter_module/pages/video/components/edit/material_select_dialog.dart';
import '../../utils/tool/resolve_cdn.dart';

// 加载页面
class Loading extends StatefulWidget {
  const Loading({super.key, this.params});
  final dynamic params;

  @override
  State<Loading> createState() => _LoadingState();
}

class _LoadingState extends State<Loading> with TickerProviderStateMixin {
  AnimationController? _animationController;
  Animation<double>? _rotationAnimation;
  Animation<double>? _scaleAnimation;
  int loadingNumber = 0;

  // 防抖节流相关
  DateTime? _lastClickTime;
  static const int _debounceTimeMs = 500; // 防抖时间500毫秒

  // 任务动画控制器
  final Map<int, AnimationController> _taskAnimationControllers = {};
  final Map<int, Animation<double>> _taskOpacityAnimations = {};
  final Map<int, Animation<Offset>> _taskSlideAnimations = {};
  final Map<int, AnimationController> _taskFadeOutControllers = {};
  final Map<int, Animation<double>> _taskFadeOutAnimations = {};

  // ==================== 数字人相关状态管理 ====================
  /// 数字人管理器实例，负责处理数字人视频生成的核心逻辑
  /// 包括蝉豆消耗确认、进度控制、错误处理等
  DigitalHumanManager? _digitalHumanManager;

  /// 数字人流程专用：控制是否可以开始进度条更新
  /// 在数字人模式下，需要等待用户确认蝉豆消耗后才能开始进度
  bool _canStartProgress = false;

  /// 数字人流程专用：API轮询计数器
  /// 用于等待数字人相关数据（material、text）准备完成
  int _pollCount = 0;

  /// 数字人流程专用：最大轮询次数限制（30次 = 60秒）
  /// 防止无限轮询，超时后提示用户重试
  static const int _maxPollCount = 30;

  // ==================== 通用进度控制状态 ====================
  Timer? progressTimer;
  Timer? finalTimer;
  bool apiCompleted = false;
  int currentProgress = 0;
  int lastCompletedTask = -1;
  int lastVisibleTask = 0;
  
  // ==================== 素材下载进度状态 ====================
  /// 当前下载的素材进度（0-100）
  Map<String, double> materialDownloadProgress = {};
  List<Map<String, dynamic>> visibleTasks = [];
  List<Map<String, dynamic>> loadingMenu = [
    {
      'id': 1,
      'name': '口播文案',
      'isLoading': false,
      'isVisible': false,
    },
    {
      'id': 2,
      'name': '口播音色',
      'isLoading': false,
      'isVisible': false,
    },
    {
      'id': 3,
      'name': '配音合成',
      'isLoading': false,
      'isVisible': false,
    },
    {
      'id': 4,
      'name': '视频素材',
      'isLoading': false,
      'isVisible': false,
    },
    {
      'id': 5,
      'name': '字幕样式',
      'isLoading': false,
      'isVisible': false,
    },
    {
      'id': 6,
      'name': '背景音乐',
      'isLoading': false,
      'isVisible': false,
    },
    {
      'id': 7,
      'name': '视频标题',
      'isLoading': false,
      'isVisible': false,
    },
    {
      'id': 8,
      'name': '视频合成',
      'isLoading': false,
      'isVisible': false,
    },
  ];

  @override
  void initState() {
    super.initState();
    VideoHandle.isCancelled = false;

    // 初始化动画控制器
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );

    _rotationAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(_animationController!);

    _scaleAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 1.4),
        weight: 40,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.4, end: 1.2),
        weight: 20,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.2, end: 1.0),
        weight: 40,
      ),
    ]).animate(_animationController!);

    _animationController?.repeat();

    // 初始化任务动画控制器
    _initTaskAnimations();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.params['digital_model_id'] != null) {
        _initDigitalHumanManager();
      }
      if (mounted) {
        setState(() {
          _updateLoadingMenuByProgress();
        });
      }
    });

    // 校验参数并开始加载
    _validateParamsAndLoad();
  }

  /// 校验参数的有效性
  void _validateParamsAndLoad() async {
    print('Loading页面接收到的参数: ${widget.params}'); // 调试日志

    // 重置轮询计数器
    _pollCount = 0;

    if (widget.params == null) {
      print('错误：没有接收到任何参数');
      Navigator.pop(context);
      return;
    }


    if (widget.params.containsKey('editVideoParams')) {
      final params = jsonDecode(widget.params['editVideoParams']);

      // ==================== 数字人自由剪辑流程处理 ====================
      if (params['digital_model_id'] != null) {
        _initDigitalHumanManager();

        print('检测到数字人模型ID，进入数字人流程: ${params['digital_model_id']}');

        // 检查是否已有完整的素材数据
        var saleHasMaterial = params['type'] == 'createPeopleSale' && params['material'] != null && params['material'].isNotEmpty;
        if (saleHasMaterial || params['type'] == 'createPeopleLive') {
          print('数字人素材数据已准备完成，直接生成视频');

          // 等待数字人管理器初始化完成
          await _waitForDigitalHumanManager();

          // 使用数字人管理器生成视频（跳过API调用）
          if (_digitalHumanManager != null) {
            await _digitalHumanManager!.generateDigitalVideo(
              params: params,
              videoData: params,
              context: context,
            );
          } else {
            print('错误：数字人管理器初始化失败');
            Navigator.pop(context);
          }
        } else {
          print('数字人素材数据未准备，需要调用API获取');
          // 素材数据未准备完成，需要通过API获取
          _getVideoApi();
        }
        return;
      }

      print('获取到自由剪辑的参数，开始走这个流程');

      final res = await VideoHandle.freeClipsVideo(
        widget.params['editVideoParams'],
        onDownloadStart: (int totalCount, List<String> fileNames) {
          // 在开始下载时，接收实际要下载的文件列表（已经经过轮播或截取处理）
          print('✅ 实际要下载 $totalCount 个文件 (原始素材: ${jsonDecode(widget.params['editVideoParams'])['material']?.length ?? 0} 个)');
        },
        onTotalProgressUpdate: (double totalProgress, int completedCount, int totalCount) {
          // 直接接收计算好的总进度，不需要外部自己算
          setState(() {
            print('📊 总下载进度: ${(totalProgress * 100).toStringAsFixed(2)}% ($completedCount/$totalCount 已完成)');
            loadingNumber = (totalProgress * 100).toInt();
            _updateLoadingMenuByProgress(); // 更新任务状态
          });
        },
        onFileCompleted: (String filename, String filePath) {
          // 文件下载完成回调
          print('素材下载完成: $filename');
        },
      );
      
      Navigator.pushReplacementNamed(
        context,
        RouteName.editVideo,
        arguments: {
          'videoUrl': res['videoUrl'],
          'audioVideo': '', // 原视频音轨
          'voiceUrl': res['voiceUrl'], // 人声音轨
          'bgmUrl': res['bgmUrl'], // bgm音轨
          'voiceContent': jsonEncode(params['voiceContent']), // 人声资源
          'bgmContent': jsonEncode(params['bgmContent']), // bgm资源
          'alignment_resp': jsonEncode({
            'font_default': params['fontContent'],
            'subtitle_srt_url': res['srtUrl']
          }),
          'product': jsonEncode(params['product']),
          'material': jsonEncode(params['material']),
          'title': params['titleContent'],
          'clipScene': widget.params?['clipScene'] ?? 'VideoCut'
        },
      );
      return;
    }

    final awemeId = widget.params['aweme_id'];
    final productId = widget.params['product_id'] ?? '';

    if (awemeId == null) {
      print('错误：缺少必要的参数 - aweme_id: $awemeId, product_id: $productId');
      Navigator.pop(context);
      return;
    }

    print('参数校验通过，开始加载视频数据...');
    _getVideoApi();
  }

  @override
  void dispose() {
    _animationController?.dispose();
    // 清理任务动画控制器
    for (var controller in _taskAnimationControllers.values) {
      controller.dispose();
    }
    _taskAnimationControllers.clear();
    // 清理淡出动画控制器
    for (var controller in _taskFadeOutControllers.values) {
      controller.dispose();
    }
    _taskFadeOutControllers.clear();
    progressTimer?.cancel();
    finalTimer?.cancel();
    _digitalHumanManager?.dispose();
    
    // 设置取消状态，中断视频下载和合并流程
    VideoHandle.isCancelled = true;
    print('页面退出，已设置取消状态');
    
    super.dispose();
  }

  /// 初始化任务动画控制器
  void _initTaskAnimations() {
    for (int i = 0; i < loadingMenu.length; i++) {
      final controller = AnimationController(
        duration: const Duration(milliseconds: 500),
        vsync: this,
      );

      _taskAnimationControllers[i] = controller;

      // 透明度动画
      _taskOpacityAnimations[i] = Tween<double>(
        begin: 0.0,
        end: 1.0,
      ).animate(CurvedAnimation(
        parent: controller,
        curve: Curves.easeInOut,
      ));

      // 滑动动画
      _taskSlideAnimations[i] = Tween<Offset>(
        begin: const Offset(0, 0.5), // 从下方滑入
        end: Offset.zero,
      ).animate(CurvedAnimation(
        parent: controller,
        curve: Curves.easeOutCubic,
      ));

      // 淡出动画控制器
      final fadeOutController = AnimationController(
        duration: const Duration(milliseconds: 800),
        vsync: this,
      );
      _taskFadeOutControllers[i] = fadeOutController;

      // 淡出动画
      _taskFadeOutAnimations[i] = Tween<double>(
        begin: 1.0,
        end: 0.0,
      ).animate(CurvedAnimation(
        parent: fadeOutController,
        curve: Curves.easeInOut,
      ));

      // 如果任务初始可见，立即播放动画
      if (loadingMenu[i]['isVisible'] == true) {
        controller.forward();
      }
    }
  }

  /// ==================== 数字人管理器等待逻辑 ====================
  /// 等待数字人管理器初始化完成
  ///
  /// 由于数字人管理器在initState中异步初始化，而某些数字人流程
  /// 可能在管理器初始化完成前就需要使用，因此需要等待机制
  ///
  /// 超时机制：最多等待5秒，防止无限等待
  Future<void> _waitForDigitalHumanManager() async {
    const int maxWaitTime = 5000; // 最大等待时间：5秒
    const int waitInterval = 100; // 检查间隔：100毫秒
    int totalWaited = 0;

    // 轮询检查管理器是否已初始化
    while (_digitalHumanManager == null && totalWaited < maxWaitTime) {
      await Future.delayed(Duration(milliseconds: waitInterval));
      totalWaited += waitInterval;
    }

    // 记录初始化结果
    if (_digitalHumanManager == null) {
      print('警告：数字人管理器初始化超时（${maxWaitTime}ms）');
    } else {
      print('数字人管理器初始化完成，耗时：${totalWaited}ms');
    }
  }

  /// ==================== 数字人管理器初始化 ====================
  /// 初始化数字人管理器及其回调函数
  ///
  /// 该方法负责：
  /// 1. 创建DigitalHumanManager实例并配置所有回调
  /// 2. 初始化数字人相关逻辑
  /// 3. 根据流程类型决定是否立即启动进度控制
  Future<void> _initDigitalHumanManager() async {
    // 检查组件是否还挂载，避免在已销毁的组件上执行操作
    if (!mounted) {
      print('组件已销毁，跳过数字人管理器初始化');
      return;
    }

    _digitalHumanManager = DigitalHumanManager(
      // ========== 进度完成回调 ==========
      onProgressComplete: _completeProgress,

      // ========== 错误处理回调 ==========
      onError: _showErrorDialog,
      onTaskComplete: (taskId, data) async {
        print('=== loading.dart onTaskComplete 被调用 ===');
        print('taskId: $taskId');
        print('data: $data');
        print('mounted: $mounted');

        // 确保组件仍然挂载才执行页面跳转
        if (mounted) {
          print('组件已挂载，准备跳转页面');

          final videoUrl = await downloadToLocal(data['video_url'],
              'digital_model_${taskId}_${data['digital_model_id']}.mp4');

          // 构建编辑页面所需参数
          final arguments = {
            'videoUrl': videoUrl,
            'product': jsonEncode(data['product'] ?? {}),
            'title': data['title'] ?? '',
            'material': jsonEncode([]),
            'digital_model_id': data['digital_model_id'],
            'clipScene': 'DigitalPersonCut'
          };

          print('编辑页面参数: $arguments');

          // 跳转到视频编辑页面
          Navigator.pushReplacementNamed(
            context,
            RouteName.editVideo,
            arguments: arguments,
          );

          print('页面跳转执行完成');
        } else {
          print('组件未挂载，跳过页面跳转');
        }
      },

      // ========== 返回弹窗状态变化回调 ==========
      /// 当数字人返回确认弹窗显示/隐藏状态改变时触发
      /// 用于刷新UI以正确显示弹窗
      onBackPopupChanged: (isVisible) {
        print('返回弹窗状态变化: $isVisible');
        if (mounted) {
          setState(() {});
        }
      },

      // ========== 用户取消生成回调 ==========
      /// 用户在返回确认弹窗中选择退出时触发
      onNavigateBack: () {
        print('用户确认退出数字人生成流程');
        if (mounted) {
          Navigator.pop(context);
        }
      },

      // ========== 进度控制回调 ==========
      /// 暂停loading进度（显示蝉豆弹窗时）
      onPauseLoading: () {
        print('暂停loading进度');
        _pauseProgress();
      },

      /// 恢复loading进度（关闭蝉豆弹窗时）
      onResumeLoading: () {
        print('恢复loading进度');
        _resumeProgress();
      },

      /// 开始loading进度（用户确认消耗蝉豆后）
      onStartProgress: () {
        print('用户确认消耗蝉豆，开始loading进度');
        if (mounted) {
          setState(() {
            _canStartProgress = true;
          });
          _startProgressControl();
        }
      },
    );

    // 初始化数字人相关逻辑
    print('开始初始化数字人逻辑');
    await _digitalHumanManager!.initDigitalLogic(widget.params);
    print('数字人逻辑初始化完成');

    // 再次检查组件是否还挂载，因为initDigitalLogic是异步的
    if (!mounted) {
      print('组件已销毁，跳过后续初始化步骤');
      return;
    }

    // ========== 进度控制启动逻辑 ==========
    if (!(_digitalHumanManager?.isDigitalClipMode == true)) {
      // 非数字人模式：直接启动进度控制
      print('非数字人模式，直接启动进度控制');
      if (mounted) {
        _canStartProgress = true;
        _startProgressControl();
      }
    } else {
      // 数字人模式：等待用户确认蝉豆消耗后再启动进度
      print('数字人模式，等待用户确认蝉豆消耗');
    }
  }

  /// 更新可见任务
  void _updateVisibleTasks() {
    final allVisible =
        loadingMenu.where((item) => item['isVisible'] == true).toList();

    if (allVisible.length <= 3) {
      visibleTasks = List<Map<String, dynamic>>.from(allVisible);
    } else {
      // 显示最新的3个可见任务
      visibleTasks = List<Map<String, dynamic>>.from(
          allVisible.sublist(allVisible.length - 3));
    }
  }

  /// ==================== 进度控制启动 ====================
  /// 启动进度条更新控制
  ///
  /// 数字人模式特殊处理：
  /// - 需要等待用户确认蝉豆消耗后才能开始进度
  /// - 通过_canStartProgress标志控制启动时机
  void _startProgressControl() {
    // 数字人模式下的启动条件检查
    if (_digitalHumanManager?.isDigitalClipMode == true && !_canStartProgress) {
      print('数字人模式下进度启动被阻止，等待用户确认蝉豆消耗');
      return;
    }

    const fastProgressLimit = 80;
    const slowProgressLimit = 95;
    const ultraSlowProgressLimit = 99;
    const updateInterval = Duration(milliseconds: 200);

    progressTimer = Timer.periodic(updateInterval, (timer) {
      if (!apiCompleted) {
        if (currentProgress < fastProgressLimit) {
          currentProgress +=
              ((fastProgressLimit - currentProgress) / 40 + 0.5).round();
        } else if (currentProgress < slowProgressLimit) {
          currentProgress += 1;
        } else if (currentProgress < ultraSlowProgressLimit) {
          currentProgress += 1;
        }

        if (currentProgress >= ultraSlowProgressLimit) {
          currentProgress = ultraSlowProgressLimit;
        }

        if (mounted) {
          setState(() {
            loadingNumber = currentProgress;
            _updateLoadingMenuByProgress(); // 更新任务状态
          });
        }
      }
    });
  }

  /// 完成进度控制
  void _completeProgress() {
    if (apiCompleted) return;

    apiCompleted = true;
    progressTimer?.cancel();
    finalTimer?.cancel();

    // 确保所有任务都显示并完成
    if (mounted) {
      setState(() {
        currentProgress = 100;
        loadingNumber = 100;
        _updateLoadingMenuByProgress(); // 更新任务状态
      });
    }

  }

  /// 暂停进度控制
  void _pauseProgress() {
    progressTimer?.cancel();
    finalTimer?.cancel();
  }

  /// 恢复进度控制
  void _resumeProgress() {
    if (!apiCompleted) {
      _startProgressControl();
    }
  }

  /// 显示错误对话框
  void _showErrorDialog(String message) {
    // 检查widget是否还存在，避免在已dispose的widget上操作
    if (!mounted) {
      print('Widget已dispose，跳过错误对话框显示');
      return;
    }

    // 延迟显示错误对话框，避免在 initState 中调用 showDialog
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // 再次检查mounted状态，因为addPostFrameCallback是异步的
      if (!mounted) {
        print('Widget已dispose，跳过错误对话框显示（PostFrameCallback）');
        return;
      }

      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('提示'),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () {
                // 安全地关闭对话框和返回上一页
                if (mounted && Navigator.canPop(context)) {
                  Navigator.of(context).pop(); // 关闭对话框
                }
                if (mounted && Navigator.canPop(context)) {
                  Navigator.of(context).pop(); // 返回上一页
                }
              },
              child: const Text('确定'),
            ),
          ],
        ),
      );
    });
  }

  /// 防抖检查
  bool _canClick() {
    final now = DateTime.now();
    if (_lastClickTime == null ||
        now.difference(_lastClickTime!).inMilliseconds > _debounceTimeMs) {
      _lastClickTime = now;
      return true;
    }
    return false;
  }

  /// ==================== 返回确认弹窗控制 ====================
  /// 显示返回确认弹窗
  ///
  /// 数字人流程特殊处理：
  /// 1. 如果蝉豆消耗弹窗正在显示，直接返回（避免弹窗冲突）
  /// 2. 否则显示数字人专用的返回确认弹窗
  ///
  /// 非数字人流程：显示通用返回确认弹窗
  void _showBackPopup() {
    // 防抖检查
    if (!_canClick()) return;

    // ========== 数字人流程处理 ==========
    if (_digitalHumanManager?.isDigitalClipMode == true) {
      print('数字人流程返回处理');

      // 检查蝉豆弹窗状态，避免弹窗冲突
      if (_digitalHumanManager?.showBeanPopup == true) {
        print('蝉豆弹窗正在显示，直接返回避免冲突');
        Navigator.pop(context);
        return;
      }

      // 显示数字人专用返回确认弹窗
      print('显示数字人返回确认弹窗');
      _digitalHumanManager?.showBackPopupDialog();
      if (mounted) {
        setState(() {});
      }
    } else {
      // ========== 非数字人流程处理 ==========
      print('非数字人流程，显示通用返回确认弹窗');
      _showGeneralBackPopup();
    }
  }

  /// 隐藏返回确认弹窗
  void _hideBackPopup() {
    if (!_canClick()) return;
    _digitalHumanManager?.hideBackPopupDialog();
    if (mounted) {
      setState(() {});
    }
  }

  /// ==================== 通用返回确认弹窗 ====================
  /// 显示非数字人流程的返回确认弹窗
  ///
  /// 特点：
  /// 1. 使用自定义样式设计，保持与应用整体风格一致
  /// 2. 明确告知用户退出后果（视频生成中断）
  /// 3. 提供取消和确定两个选项，使用渐变色突出确定按钮
  /// 4. 响应式设计，适配不同屏幕尺寸
  void _showGeneralBackPopup() {
    print('显示非数字人流程返回确认弹窗');

    showDialog(
      context: context,
      barrierDismissible: true, // 允许点击外部关闭
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16.r),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(height: 16.h),

              // 弹窗标题
              Text(
                '确定要退出吗？',
                style: TextStyle(
                  fontSize: 18.sp,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF111111),
                ),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 12.h),

              // 弹窗说明文字
              Text(
                '退出后视频将不会继续生成',
                style: TextStyle(
                  fontSize: 14.sp,
                  color: Color(0xFF666666),
                ),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 24.h),

              // 按钮组
              Row(
                children: [
                  // 取消按钮 - 继续生成
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        print('用户取消退出，继续视频生成');
                        Navigator.of(context).pop(); // 关闭弹窗
                      },
                      child: Container(
                        height: 44.h,
                        decoration: BoxDecoration(
                          color: Color(0xFFF5F5F5),
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                        child: Center(
                          child: Text(
                            '取消',
                            style: TextStyle(
                              fontSize: 16.sp,
                              color: Color(0xFF666666),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 12.w),

                  // 确定按钮 - 退出生成（使用渐变色设计）
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        print('用户确认退出，中断视频生成');
                        Navigator.of(context).pop(); // 关闭弹窗
                        Navigator.of(context).pop(); // 返回上一页
                      },
                      child: Container(
                        height: 44.h,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Color(0xFF4DA8FF), Color(0xFF884AFF)],
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                          ),
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                        child: Center(
                          child: Text(
                            '确定',
                            style: TextStyle(
                              fontSize: 16.sp,
                              color: Colors.white,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  /// ==================== 视频API调用 ====================
  /// 获取视频和素材数据的API调用
  ///
  /// 处理流程：
  /// 1. 解析视频参数，检测是否为数字人模式
  /// 2. 调用API获取视频和素材数据
  /// 3. 根据模式类型进行不同处理：
  ///    - 数字人模式：等待管理器初始化，检查素材完整性，启动生成流程
  ///    - 非数字人模式：直接下载文件
  void _getVideoApi() async {
    print('开始API调用获取视频数据');
    print('widget.params: ${widget.params}');
    addLoadingNumber(2);

    // ========== 参数解析和模式检测 ==========
    Map<String, dynamic>? editParams;
    if (widget.params?.containsKey('editVideoParams') == true) {
      editParams = jsonDecode(widget.params!['editVideoParams']);
      print('解析editVideoParams: $editParams');
    }

    // 从传递的参数中获取各种参数，优先使用editParams中的参数
    String? awemeId = editParams?['aweme_id'] ?? widget.params?['aweme_id'];
    String? productId = editParams?['product_id'] ?? widget.params?['product_id'];
    // String? clipScene = editParams?['clipScene'] ?? widget.params?['clipScene'];
    String? materialId = editParams?['material_id'] ?? widget.params?['material_id'];

    // 数字人相关参数检测
    String? digitalModelId = editParams?['digital_model_id'] ?? widget.params?['digital_model_id'];

    // 检测数字人模式
    bool isDigitalHumanMode = digitalModelId != null && digitalModelId.toString().isNotEmpty;
    if (isDigitalHumanMode) {
      print('检测到数字人模式，digital_model_id: $digitalModelId');
    } else {
      print('非数字人模式');
    }

    // 参数校验
    if (awemeId == null && productId == null && materialId == null) {
      print('错误：缺少必要的参数');
      Navigator.pop(context);
      return;
    }

    try {
      // ========== API调用 ==========
      print('调用getVideoAndMaterial API');
      final res = await getVideoAndMaterial({'aweme_id': awemeId, 'product_id': productId});

      res as Map;
      print('API响应: $res');

      // ========== 响应状态检查 ==========
      if (res['code'] != 0 && res['code'] != 90009) {
        print('API请求失败，code: ${res['code']}');
        Fluttertoast.showToast(msg: res['msg'], timeInSecForIosWeb: 1, fontSize: 16.0);
        Navigator.pop(context);
        return;
      }

      // ========== 成功响应处理 ==========
      if (res['code'] == 0) {
        if (isDigitalHumanMode) {
          // ========== 数字人模式处理 ==========
          print('进入数字人模式处理流程');

          // 检查数字人必需的数据是否完整
          final materialData = res['data']['material'] == null ? [] : res['data']['material'];
          final textData = res['data']['text'] ?? res['data']['title'] ?? '';

          print('检查数字人数据完整性:');
          print('materialData: $materialData');
          print('textData: $textData');

          // 如果material数据或text数据为空，则需要轮询等待
          if (materialData == null ||
              (materialData is List && materialData.isEmpty) ||
              textData.toString().isEmpty) {
            _pollCount++;
            print('数字人数据不完整，开始轮询等待... (第$_pollCount次)');

            if (_pollCount >= _maxPollCount) {
              print('轮询超时，数据获取失败');
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('数据获取超时，请重试'),
                    backgroundColor: Colors.red,
                    duration: Duration(seconds: 3),
                  ),
                );
                Navigator.pop(context);
              }
              return;
            }

            await Future.delayed(const Duration(seconds: 2));
            _getVideoApi();
            return;
          }

          // 数据完整，重置轮询计数器
          _pollCount = 0;
          print('数字人数据完整，开始生成视频');

          // 等待数字人管理器初始化完成
          await _waitForDigitalHumanManager();

          // 使用数字人管理器生成视频
          if (_digitalHumanManager != null) {
            // 使用正确的参数源：如果有editParams则使用editParams，否则使用widget.params
            final paramsToUse =
                Map<String, dynamic>.from(editParams ?? widget.params!);

            // 确保text参数存在，从API响应中获取
            if (!paramsToUse.containsKey('text') ||
                paramsToUse['text'] == null ||
                paramsToUse['text'].toString().isEmpty) {
              paramsToUse['text'] =
                  res['data']['text'] ?? res['data']['title'] ?? '';
              print('从API响应中补充text参数: ${paramsToUse['text']}');
            }

            print('数字人生成使用的参数: $paramsToUse');
            await _digitalHumanManager!.generateDigitalVideo(
              params: paramsToUse,
              videoData: res['data'],
              context: context,
            );
          } else {
            print('错误：数字人管理器初始化失败');
            Navigator.pop(context);
          }
        } else {
          // ========== 非数字人模式处理 ==========
          print('非数字人模式，直接下载文件');
          _downFile(res);
        }
      } else {
        // ========== 等待重试处理 ==========
        print('等待重试...');
        await Future.delayed(const Duration(seconds: 2));
        _getVideoApi();
      }
    } catch (e) {
      print('请求视频数据时发生错误: $e');
      Navigator.pop(context);
    }
  }

  void _downFile(res) async {
    try {
      List<Map<String, dynamic>> arr = (res['data']['material'] as List<dynamic>?)?.cast<Map<String, dynamic>>() ?? [];
      if (res['data']['material'] == null || arr.isEmpty) {
        // 走本地素材逻辑弹窗找素材
        dynamic audioUrl = res['data']['audio_url'];

        if (audioUrl == null || audioUrl.toString().isEmpty) {
          audioUrl = res['data']['aweme_url'];
        }

        final audioVideo = await downloadToLocal(audioUrl.toString(), '${res['data']['aweme_id']}.wav');
        MaterialSelectDialog.show(context, [], res['data']['product'] ?? {}, audioVideo, 0, 1, false,
            '确认素材', onOk: (selectedItems, audioVideoDuration) async {
          try {
            final finalVideoUrl = await VideoHandle.mergeVideo(selectedItems, audioVideo, audioVideoDuration, false);
            Navigator.pushReplacementNamed(
              context,
              RouteName.editVideo,
              arguments: {
                'videoUrl': finalVideoUrl,
                'audioVideo': audioVideo,
                'alignment_resp': jsonEncode(res['data']['alignment_resp'] ?? {}),
                'product': jsonEncode(res['data']['product'] ?? {}),
                'material': jsonEncode(res['data']['material'] ?? []),
                'title': res['data']['title'],
                'clipScene': widget.params?['clipScene'] ?? 'SameStyleCut'
              },
            );
          } catch (e) {
            print(e);
          }
        }, onClose: () async {
          if (mounted) {
            Navigator.pop(context);
          }
        });
        return;
      }
      int materialTotalCount = arr.length;
      setState(() {
        materialDownloadProgress.clear();
      });
      final nowNum = loadingNumber;

      final outputPath = await VideoHandle.mergeDirectVideo(
        arr,
        isupload: true,
        onDownloadProgress: (String filename, double progress) {
          // 更新单个文件的下载进度
          setState(() {
            materialDownloadProgress[filename] = progress;
            // 计算总体进度并更新状态文本
            double totalProgress = materialDownloadProgress.values.fold(0.0, (a, b) => a + b) / materialTotalCount;
            loadingNumber = nowNum + (totalProgress * 100 * ((90 - nowNum) / 100)).toInt();
            _updateLoadingMenuByProgress(); // 更新任务状态
          });
        },
        onFileCompleted: (String filename, String filePath) {
        },
      );

      if (VideoHandle.isCancelled) {
        print('取消任务返回');
        return;
      }

      dynamic audioUrl = res['data']['audio_url'];

      if (audioUrl == null || audioUrl.toString().isEmpty) {
        audioUrl = res['data']['aweme_url'];
      }

      final audioVideo = await downloadToLocal(audioUrl.toString(), '${res['data']['aweme_id']}.wav');
      addLoadingNumber(5);

      print('音频下载完成${audioVideo}');
      // 使用VideoHandle合并音频和视频
      final finalVideoPath = await VideoHandle.addAudioToVideo(outputPath.toString(), audioVideo);
      setLoadingNumber(100);

      Navigator.pushReplacementNamed(
        context,
        RouteName.editVideo,
        arguments: {
          'videoUrl': finalVideoPath,
          'audioVideo': audioVideo,
          'alignment_resp': jsonEncode(res['data']['alignment_resp'] ?? {}),
          'product': jsonEncode(res['data']['product'] ?? {}),
          'material': jsonEncode(res['data']['material'] ?? []),
          'title': res['data']['title'],
          'clipScene': widget.params?['clipScene'] ?? 'SameStyleCut'
        },
      );
    } catch (e) {
      print('音频合并失败: $e');
      // 显示错误提示给用户
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('音频下载失败: ${e.toString()}'),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 3),
          ),
        );
        // 延迟后返回上一页
        Future.delayed(Duration(seconds: 3), () {
          if (mounted) {
            Navigator.pop(context);
          }
        });
      }
    }
  }

  /// 根据 loadingNumber 更新 loadingMenu 的状态
  /// loadingNumber 范围 0-100，8个任务平均分配，每个任务占 12.5%
  /// 只显示最多3个任务，实现滚动窗口效果
  void _updateLoadingMenuByProgress() {
    final double progressPerTask = 100.0 / loadingMenu.length; // 12.5%
    const int maxVisibleTasks = 3; // 最多同时显示3个任务
    
    // 找出所有应该激活的任务（已完成或进行中）
    List<int> activeTasks = [];
    
    for (int i = 0; i < loadingMenu.length; i++) {
      final taskStartProgress = i * progressPerTask; // 任务开始的进度点
      final taskEndProgress = (i + 1) * progressPerTask; // 任务结束的进度点
      
      if (loadingNumber >= taskStartProgress) {
        activeTasks.add(i);
        
        // 判断任务状态
        if (loadingNumber >= taskEndProgress) {
          // 任务已完成
          loadingMenu[i]['isLoading'] = true;
        } else {
          // 任务进行中
          loadingMenu[i]['isLoading'] = false;
        }
      } else {
        // 未开始的任务
        loadingMenu[i]['isLoading'] = false;
      }
    }

    // 决定哪些任务应该可见（只显示最近的3个激活任务）
    List<int> visibleTaskIndices = [];
    if (activeTasks.length <= maxVisibleTasks) {
      // 激活任务数不超过3个，全部显示
      visibleTaskIndices = activeTasks;
    } else {
      // 激活任务超过3个，只显示最近的3个
      visibleTaskIndices = activeTasks.sublist(activeTasks.length - maxVisibleTasks);
    }

    // 更新所有任务的可见性
    for (int i = 0; i < loadingMenu.length; i++) {
      bool shouldBeVisible = visibleTaskIndices.contains(i);
      bool wasVisible = loadingMenu[i]['isVisible'] == true;
      
      loadingMenu[i]['isVisible'] = shouldBeVisible;
      
      // 如果任务从不可见变为可见，触发进入动画
      if (shouldBeVisible && !wasVisible) {
        // 重置淡出动画状态
        _taskFadeOutControllers[i]?.reset();
        // 触发进入动画
        _taskAnimationControllers[i]?.reset();
        _taskAnimationControllers[i]?.forward();
      }
    }
    
    _updateVisibleTasks();
  }

  void setLoadingNumber(int number) {
    if (mounted) {
      // 添加 mounted 检查
      setState(() {
        loadingNumber = number;
        _updateLoadingMenuByProgress(); // 更新任务状态
      });
    }
  }

  void addLoadingNumber(int number) {
    if (mounted) {
      // 添加 mounted 检查
      setState(() {
        loadingNumber += number;
        _updateLoadingMenuByProgress(); // 更新任务状态
      });
    }
  }

  Widget _buildAnimatedTaskItem(Map<String, dynamic> task) {
    final index = task['id'] - 1; // 任务ID从1开始，索引从0开始
    final controller = _taskAnimationControllers[index];
    final opacityAnimation = _taskOpacityAnimations[index];
    final slideAnimation = _taskSlideAnimations[index];
    final fadeOutController = _taskFadeOutControllers[index];
    final fadeOutAnimation = _taskFadeOutAnimations[index];

    if (controller == null ||
        opacityAnimation == null ||
        slideAnimation == null ||
        fadeOutController == null ||
        fadeOutAnimation == null) {
      return SizedBox.shrink();
    }

    return AnimatedBuilder(
      animation: Listenable.merge([controller, fadeOutController]),
      builder: (context, child) {
        // 计算最终透明度：淡入透明度 * 淡出透明度
        final finalOpacity = opacityAnimation.value * fadeOutAnimation.value;

        return Transform.scale(
          scale: fadeOutAnimation.value * 0.3 + 0.7, // 淡出时稍微缩小
          child: Opacity(
            opacity: finalOpacity,
            child: SlideTransition(
              position: slideAnimation,
              child: Padding(
                padding: EdgeInsets.only(top: 12.h),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      child: task['isLoading']
                          ? Image.network(
                              resolveCDN('@cdn?ab4981be8dd6'),
                              width: 18.w,
                              height: 18.h,
                            )
                          : SizedBox(
                              width: 14.w,
                              height: 14.h,
                              child: CircularProgressIndicator(
                                strokeWidth: 1.5,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Color(0xFF8B5CF6),
                                ),
                              ),
                            ),
                    ),
                    SizedBox(width: 4.w),
                    Text(
                      task['name'],
                      style: TextStyle(
                        color: Color(0xFFCCCCCC),
                        fontSize: 12.sp,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTaskList() {
    return Container(
      height: 120.h, // 固定高度以容纳3个任务项
      child: Column(
        mainAxisAlignment: MainAxisAlignment.start,
        children:
            visibleTasks.map((task) => _buildAnimatedTaskItem(task)).toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_animationController == null ||
        _rotationAnimation == null ||
        _scaleAnimation == null) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    return WillPopScope(
      /// ==================== 系统返回拦截处理 ====================
      /// 拦截系统返回按钮，根据不同模式处理返回逻辑
      ///
      /// 数字人模式特殊处理：
      /// 1. 如果蝉豆弹窗正在显示，允许直接返回（避免用户被困）
      /// 2. 否则显示数字人专用返回确认弹窗
      ///
      /// 非数字人模式：显示通用返回确认弹窗
      onWillPop: () async {
        print('系统返回按钮被触发');

        // ========== 数字人模式返回处理 ==========
        if (_digitalHumanManager?.isDigitalClipMode == true) {
          print('数字人模式返回拦截处理');

          // 蝉豆弹窗显示时允许直接返回，避免用户被困
          if (_digitalHumanManager?.showBeanPopup == true) {
            print('蝉豆弹窗显示中，允许直接返回');
            return true; // 允许直接返回
          }

          // 显示数字人返回确认弹窗
          print('显示数字人返回确认弹窗');
          _showBackPopup();
          return false; // 阻止默认返回行为
        } else {
          // ========== 非数字人模式返回处理 ==========
          print('非数字人模式返回拦截处理');
          _showBackPopup();
          return false; // 阻止默认返回行为
        }
      },
      child: Scaffold(
        extendBodyBehindAppBar: true,
        backgroundColor: Color(0xFF22262C),
        body: Stack(
          children: [
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  AnimatedBuilder(
                    animation: _animationController!,
                    builder: (context, child) {
                      return Transform.rotate(
                        angle: _rotationAnimation!.value * 2 * 3.14159,
                        child: Transform.scale(
                            scale: _scaleAnimation!.value,
                            child: Image.asset(
                                'asset/images/home/kj_loading.png',
                                width: 150.w,
                                height: 150.h)),
                      );
                    },
                  ),
                  Transform.translate(
                    offset: const Offset(0, -20), // 向上移动10单位（x不变，y减少10）
                    child: Column(
                      children: [
                        Text('一键成片中...${loadingNumber}%',
                            style: TextStyle(
                                color: Colors.white, fontSize: 16.sp)),
                        _buildTaskList(),
                        SizedBox(height: 20.h),
                        // 取消按钮
                        GestureDetector(
                          onTap: () {
                            // 防抖检查
                            _showBackPopup();
                          },
                          child: Container(
                            width: 72.w,
                            height: 32.h,
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: Colors.white,
                                width: 1,
                              ),
                              borderRadius: BorderRadius.circular(48.h),
                            ),
                            child: Center(
                              child: Text(
                                '取消',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14.sp,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                            ),
                          ),
                        )
                      ],
                    ),
                  )
                ],
              ),
            ),

            // ========== 数字人模式专用UI组件 ==========
            // 数字人模式下的"稍后观看"按钮
            // 允许用户在不中断生成过程的情况下退出页面
            if (_digitalHumanManager?.isDigitalClipMode == true)
              Positioned(
                bottom: 60.h,
                left: 0,
                right: 0,
                child: Center(
                  child: GestureDetector(
                    onTap: () {
                      // 防抖检查
                      // if (!_canClick()) return;
                      // print('数字人模式：用户点击稍后观看');
                      _showBackPopup();
                    },
                    child: Container(
                      width: 200.w,
                      height: 44.h,
                      decoration: BoxDecoration(
                        color: Color(0xFF3A3A3A),
                        borderRadius: BorderRadius.circular(8.h),
                      ),
                      child: Center(
                        child: Text(
                          '稍后观看',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),

            // 返回确认弹窗 - 只在数字人流程下显示
            if (_digitalHumanManager?.isDigitalClipMode == true &&
                _digitalHumanManager?.isBackPopupVisible == true)
              _buildBackPopup(),
          ],
        ),
      ),
    );
  }

  /// ==================== 数字人专用返回确认弹窗构建 ====================
  /// 构建数字人模式下的返回确认弹窗
  ///
  /// 特点：
  /// 1. 使用渐变色确定按钮，提升视觉效果
  /// 2. 明确告知用户数字人生成状态和后续查看方式
  /// 3. 防抖处理，避免重复点击
  /// 4. 响应式设计，适配不同屏幕尺寸
  Widget _buildBackPopup() {
    return Container(
      color: Colors.black.withOpacity(0.5),
      child: Center(
        child: Container(
          width: 300.w,
          padding: EdgeInsets.all(24.w),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16.w),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 弹窗标题
              Text(
                '确认退出?',
                style: TextStyle(
                  fontSize: 18.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                ),
              ),
              SizedBox(height: 12.h),

              // 弹窗说明文字
              Text(
                '数字人正在成片中，\n退出后可在我的「创作记录」中查看',
                style: TextStyle(
                  fontSize: 14.sp,
                  color: Color(0xFF666666),
                  height: 1.4,
                ),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 24.h),

              // 按钮组
              Column(
                children: [
                  // 确定按钮 - 使用渐变色设计
                  GradientWidget(
                    colors: GradientPresets.bluePurple,
                    borderRadius: BorderRadius.circular(8.w),
                    width: double.infinity,
                    height: 50.h,
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(8.w),
                        onTap: () {
                          // 防抖检查
                          if (!_canClick()) return;
                          print('用户确认退出数字人生成流程');
                          _hideBackPopup();
                          Navigator.pop(context);
                        },
                        child: Center(
                          child: Text(
                            '确定',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16.sp,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: 10.h),

                  // 取消按钮 - 继续生成
                  Container(
                    width: double.infinity,
                    height: 40.h,
                    child: TextButton(
                      onPressed: () {
                        print('用户取消退出，继续数字人生成');
                        _hideBackPopup();
                      },
                      style: TextButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8.w),
                        ),
                      ),
                      child: Text(
                        '取消',
                        style: TextStyle(
                          color: Color(0xFF999999),
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
