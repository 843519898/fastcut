import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// 渐变色视频进度条组件
/// 可自定义渐变色、背景色、缓冲色等
/// 支持拖拽、点击快进，适用于视频播放器场景
class GradientVideoProgressBar extends StatelessWidget {
  /// 当前播放进度
  final Duration position;

  /// 视频总时长
  final Duration duration;

  /// 已缓冲时长（FijkPlayer适配版本）
  final Duration buffered;

  /// 拖拽/点击进度条时的回调
  final ValueChanged<Duration> onSeek;

  /// 渐变色
  final List<Color> gradientColors;

  /// 背景色
  final Color backgroundColor;

  /// 缓冲色
  final Color bufferedColor;

  /// 进度条高度（已改为自适应屏幕，单位为4.h）
  final double barHeight;

  const GradientVideoProgressBar({
    Key? key,
    required this.position,
    required this.duration,
    required this.buffered,
    required this.onSeek,
    this.gradientColors = const [Color(0xFF4DA8FF), Color(0xFF884AFF)],
    this.backgroundColor = const Color(0x1AFFFFFF),
    this.bufferedColor = const Color(0x4DFFFFFF),
    this.barHeight = 0, // 由4.h动态赋值
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final double realBarHeight = 4.h;
    return LayoutBuilder(
      builder: (context, constraints) {
        final totalWidth = constraints.maxWidth;
        final playedPercent = duration.inMilliseconds == 0
            ? 0.0
            : position.inMilliseconds / duration.inMilliseconds;
        final bufferedPercent = duration.inMilliseconds == 0
            ? 0.0
            : buffered.inMilliseconds / duration.inMilliseconds;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragUpdate: (details) {
            final dx = details.localPosition.dx.clamp(0.0, totalWidth);
            final newPosition = Duration(
              milliseconds: (duration.inMilliseconds * (dx / totalWidth)).toInt(),
            );
            onSeek(newPosition);
          },
          onTapDown: (details) {
            final dx = details.localPosition.dx.clamp(0.0, totalWidth);
            final newPosition = Duration(
              milliseconds: (duration.inMilliseconds * (dx / totalWidth)).toInt(),
            );
            onSeek(newPosition);
          },
          child: Stack(
            children: [
              // 背景条（无圆角）
              Container(
                width: totalWidth,
                height: realBarHeight,
                color: backgroundColor,
              ),
              // 已缓冲部分（无圆角）
              if (bufferedPercent > 0)
                Positioned(
                  left: 0,
                  width: totalWidth * bufferedPercent,
                  top: 0,
                  bottom: 0,
                  child: Container(
                    color: bufferedColor,
                  ),
                ),
              // 已播放部分（渐变色，无圆角）
              Container(
                width: totalWidth * playedPercent,
                height: realBarHeight,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: gradientColors,
                  ),
                ),
              ),
              // 已去除滑块（白色球）
            ],
          ),
        );
      },
    );
  }
} 
