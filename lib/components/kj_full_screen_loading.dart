import 'package:flutter/material.dart';
import 'dart:async'; // 导入 Timer
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// 全屏加载组件，使用Overlay实现，支持全局调用和关闭。
/// 使用方法：
///   FullScreenLoading.show(context, text: '加载中...');
///   FullScreenLoading.hide(context);
class KjFullScreenLoading {
  static OverlayEntry? _overlayEntry;
  static _FullScreenLoadingWidgetState? _loadingWidgetState; // 保存widget的state，便于hide时操作

  /// 显示全屏加载
  /// [context] 当前上下文
  /// [time] 可选，加载持续时间（秒）
  /// [onCancel] 可选，点击取消时的回调
  static void show(BuildContext context, {int time = 20, VoidCallback? onCancel}) {
    try {
      hide(context); // 先移除已有的
      _overlayEntry = OverlayEntry(
        builder: (context) => _FullScreenLoadingWidget(
          time: time,
          onCancel: onCancel, // 传递onCancel回调
          onStateCreated: (state) {
            _loadingWidgetState = state;
          },
        ),
      );
      Overlay.of(context, rootOverlay: true)?.insert(_overlayEntry!);
      print('FullScreenLoading: 显示全屏加载');
    } catch (e) {
      print('FullScreenLoading.show 异常: ' + e.toString());
    }
  }

  /// 隐藏全屏加载
  static void hide(BuildContext context) {
    try {
      if (_overlayEntry != null) {
        // 通知widget补到100%
        _loadingWidgetState?.finishAndClose();
      } else {
        print('FullScreenLoading: hide时没有可移除的OverlayEntry');
      }
    } catch (e) {
      print('FullScreenLoading.hide 异常: ' + e.toString());
      // 如果正常hide失败，尝试强制关闭
      forceHide();
    }
  }

  /// 强制关闭加载界面（用于dispose时）
  static void forceHide() {
    try {
      print('FullScreenLoading: 强制关闭加载界面');
      if (_overlayEntry != null) {
        _overlayEntry?.remove();
        _overlayEntry = null;
        _loadingWidgetState = null;
        print('FullScreenLoading: 强制移除OverlayEntry成功');
      } else {
        print('FullScreenLoading: 强制关闭时没有可移除的OverlayEntry');
      }
    } catch (e) {
      print('FullScreenLoading.forceHide 异常: ' + e.toString());
    }
  }
}

/// 内部Widget，显示全屏遮罩和加载动画
class _FullScreenLoadingWidget extends StatefulWidget {
  final int time;
  final void Function(_FullScreenLoadingWidgetState)? onStateCreated;
  final VoidCallback? onCancel; // 新增：取消回调
  const _FullScreenLoadingWidget({Key? key, required this.time, this.onStateCreated, this.onCancel}) : super(key: key);

  @override
  State<_FullScreenLoadingWidget> createState() => _FullScreenLoadingWidgetState();
}

class _FullScreenLoadingWidgetState extends State<_FullScreenLoadingWidget> with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _rotationAnimation;
  late Animation<double> _scaleAnimation;
  int loadingNumber = 0; // 进度百分比
  Timer? _timer; // 定时器
  bool _finished = false; // 是否已完成
  // 定时器用于模拟进度变化（实际项目中可根据实际进度更新）
  // 任务动画控制器
  final Map<int, AnimationController> _taskAnimationControllers = {};
  final Map<int, Animation<double>> _taskOpacityAnimations = {};
  final Map<int, Animation<Offset>> _taskSlideAnimations = {};
  final Map<int, AnimationController> _taskFadeOutControllers = {};
  final Map<int, Animation<double>> _taskFadeOutAnimations = {};


  @override
  void initState() {
    super.initState();
    // 通知外部保存state
    widget.onStateCreated?.call(this);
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
    // 启动进度定时器
    _startLoadingTimer();
  }

  void _startLoadingTimer() {
    try {
      int maxProgress = 99;
      // 计算每次+1%的间隔，让 0-99% 用 time 秒匀速增长
      int intervalMs = (widget.time * 1000 / maxProgress).ceil();
      _timer = Timer.periodic(Duration(milliseconds: intervalMs), (timer) {
        if (_finished) {
          timer.cancel();
          return;
        }
        if (loadingNumber < maxProgress) {
          setState(() {
            loadingNumber++;
          });
          if (loadingNumber % 10 == 0) {
            print('FullScreenLoading: 当前进度 '
                ' [32m$loadingNumber% [0m');
          }
        } else {
          // 达到99%后暂停，等待hide
          timer.cancel();
          print('FullScreenLoading: 进度已到99%，等待hide');
        }
      });
    } catch (e) {
      print('FullScreenLoading._startLoadingTimer 异常: ' + e.toString());
    }
  }

  /// hide时调用，补到100%并关闭
  void finishAndClose() async {
    if (_finished) return;
    _finished = true;
    try {
      _timer?.cancel();
      
      // 检查widget是否还mounted，避免在dispose时调用setState
      if (mounted && loadingNumber < 100) {
        setState(() {
          loadingNumber = 100;
        });
        print('FullScreenLoading: hide触发，进度补到100%');
        // 延迟300ms让用户看到100%
        await Future.delayed(const Duration(milliseconds: 1000));
      } else {
        print('FullScreenLoading: widget已dispose，跳过setState，直接关闭');
      }
      _onCloseLoading();
    } catch (e) {
      print('FullScreenLoading.finishAndClose 异常: ' + e.toString());
      // 即使出错也要确保关闭
      _onCloseLoading();
    }
  }

  void _onCloseLoading() {
    // 再保险：强制移除 OverlayEntry
    if (KjFullScreenLoading._overlayEntry != null) {
      KjFullScreenLoading._overlayEntry?.remove();
      KjFullScreenLoading._overlayEntry = null;
      KjFullScreenLoading._loadingWidgetState = null;
      print('FullScreenLoading: OverlayEntry 已移除');
    } else {
      print('FullScreenLoading: finishAndClose时没有可移除的OverlayEntry');
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    try {
      return Material(
        color: Colors.black.withOpacity(0.7), // 半透明遮罩
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedBuilder(
                animation: _animationController,
                builder: (context, child) {
                  return Transform.rotate(
                    angle: _rotationAnimation.value * 2 * 3.14159,
                    child: Transform.scale(
                      scale: _scaleAnimation.value,
                      child: Image.asset(
                        'asset/images/home/kj_loading.png',
                        width: 150, // 这里建议直接用像素，避免依赖外部单位扩展
                        height: 150,
                        errorBuilder: (context, error, stackTrace) {
                          return Icon(Icons.error, color: Colors.white, size: 80);
                        },
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),
              Transform.translate(
                offset: const Offset(0, -24), // 向上移动20单位
                child: Column(
                  children: [
                    Text('视频去重中  ${loadingNumber}%',
                        style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w500)),
                    const SizedBox(height: 8),
                    Text('请保持屏幕亮起，不要锁屏或切换APP', style: TextStyle(color: Color.fromRGBO(235, 235, 245, 0.6),
                    fontSize: 12.sp)),
                    SizedBox(height: 24.h),
                    InkWell(
                      onTap: () {
                        // 先关闭loading
                        _onCloseLoading();
                        // 调用父组件回调
                        if (widget.onCancel != null) {
                          widget.onCancel!();
                        }
                      },
                      child: Container(
                        width: 68.w,
                        height: 32.h,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(40.r),
                          border: Border.all(color: Colors.white, width: 1),
                        ),
                        child: Center(
                          child: Text('取消', style: TextStyle(color: Colors.white, fontSize: 14.sp)),
                        ),
                      ),
                    )
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    } catch (e) {
      print('FullScreenLoadingWidget.build 异常: ' + e.toString());
      return const SizedBox.shrink();
    }
  }
}