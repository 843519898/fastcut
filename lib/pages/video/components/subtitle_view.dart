import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../models/subtitle.m.dart';
import '../../../utils/tool/font_manager.dart';

class SubtitleView extends StatelessWidget {
  final List<dynamic> subtitles;
  final Duration currentPosition;
  final double? fontSize;
  final Color? textColor;
  final Color? backgroundColor;
  final TextStyle? customStyle;
  final SubtitleFontConfig? fontConfig; // 新增字体配置参数

  const SubtitleView({
    Key? key,
    required this.subtitles,
    required this.currentPosition,
    this.fontSize,
    this.textColor,
    this.backgroundColor,
    this.customStyle,
    this.fontConfig, // 新增字体配置参数
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    // 如果没有字体配置，直接隐藏字幕
    if (fontConfig == null) {
      return const SizedBox.shrink();
    }
    // 查找当前时间应该显示的字幕
    final currentSubtitle = subtitles.firstWhere(
      (subtitle) => subtitle.isTimeInRange(currentPosition),
      orElse: () => Subtitle(
        index: -1,
        start: Duration.zero,
        end: Duration.zero,
        text: '',
      ),
    );

    // 如果没有字幕显示空容器
    if (currentSubtitle.index == -1) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: backgroundColor ?? Colors.black.withOpacity(0.5),
        borderRadius: BorderRadius.circular(4.r),
      ),
      child: _buildSubtitleText(currentSubtitle.text),
    );
  }

  /// 构建带轮廓效果的字幕文本
  Widget _buildSubtitleText(String text) {
    // 如果有自定义字体配置，使用配置的样式
    if (fontConfig != null) {
      return _buildStyledText(text);
    }
    
    // 否则使用默认样式
    return Text(
      text,
      style: customStyle ?? TextStyle(
        color: textColor ?? Colors.white,
        fontSize: fontSize ?? 16.sp,
        fontWeight: FontWeight.w500,
      ),
      textAlign: TextAlign.center,
    );
  }

  /// 构建带样式的文本（支持轮廓效果）
  Widget _buildStyledText(String text) {
    // 检查字体是否可用
    final fontFamily = FontManager.getFontFamily(fontConfig!.fontId);
    
    final baseStyle = TextStyle(
      color: fontConfig!.color,
      fontSize: fontSize ?? 16.sp,
      fontWeight: FontWeight.w500,
      fontFamily: fontFamily,
    );

    // 如果没有轮廓配置，直接返回普通文本
    if (fontConfig!.outline == null) {
      return Text(
        text,
        style: baseStyle,
        textAlign: TextAlign.center,
      );
    }

    // 有轮廓配置，使用CustomPaint绘制带轮廓的文本
    return CustomPaint(
      painter: SubtitleTextPainter(
        text: text,
        style: baseStyle,
        outline: fontConfig!.outline!,
        textAlign: TextAlign.center,
      ),
      child: Container(
        width: double.infinity,
        height: (fontSize ?? 16.sp) * 1.5, // 给文本留出足够的高度
      ),
    );
  }
}

/// 自定义文本绘制器，支持轮廓效果
class SubtitleTextPainter extends CustomPainter {
  final String text;
  final TextStyle style;
  final SubtitleOutline outline;
  final TextAlign textAlign;

  SubtitleTextPainter({
    required this.text,
    required this.style,
    required this.outline,
    required this.textAlign,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final textPainter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textAlign: textAlign,
    );
    textPainter.layout(maxWidth: size.width);

    // 计算文本位置（居中）
    final textPosition = Offset(
      (size.width - textPainter.width) / 2,
      (size.height - textPainter.height) / 2,
    );

    // 绘制轮廓
    _drawTextWithOutline(canvas, textPainter, textPosition);
  }

  /// 绘制带轮廓的文本
  void _drawTextWithOutline(Canvas canvas, TextPainter textPainter, Offset position) {
    // 创建轮廓样式
    final outlineStyle = style.copyWith(color: outline.color);
    final outlinePainter = TextPainter(
      text: TextSpan(text: text, style: outlineStyle),
      textDirection: TextDirection.ltr,
      textAlign: textAlign,
    );
    outlinePainter.layout(maxWidth: textPainter.width);

    // 绘制轮廓 - 在8个方向上绘制相同文本
    final offsets = [
      Offset(-outline.width, -outline.width), // 左上
      Offset(0, -outline.width), // 上
      Offset(outline.width, -outline.width), // 右上
      Offset(-outline.width, 0), // 左
      Offset(outline.width, 0), // 右
      Offset(-outline.width, outline.width), // 左下
      Offset(0, outline.width), // 下
      Offset(outline.width, outline.width), // 右下
    ];

    for (final offset in offsets) {
      outlinePainter.paint(canvas, position + offset);
    }

    // 绘制主文本
    textPainter.paint(canvas, position);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return true;
  }
} 