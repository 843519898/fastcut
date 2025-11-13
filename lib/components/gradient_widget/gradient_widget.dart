import 'package:flutter/material.dart';

/// 渐变组件类型枚举
enum GradientType {
  /// 线性渐变
  linear,

  /// 径向渐变
  radial,

  /// 扫描渐变
  sweep,
}

/// 支持渐变文字和背景的通用组件
class GradientWidget extends StatelessWidget {
  /// 子组件
  final Widget? child;

  /// 文字内容（当用作渐变文字时）
  final String? text;

  /// 文字样式
  final TextStyle? textStyle;

  /// 渐变颜色列表
  final List<Color> colors;

  /// 渐变类型
  final GradientType gradientType;

  /// 线性渐变的开始位置
  final AlignmentGeometry begin;

  /// 线性渐变的结束位置
  final AlignmentGeometry end;

  /// 径向渐变的中心点
  final AlignmentGeometry center;

  /// 径向渐变的半径
  final double radius;

  /// 扫描渐变的中心点
  final AlignmentGeometry sweepCenter;

  /// 扫描渐变的起始角度
  final double startAngle;

  /// 扫描渐变的结束角度
  final double endAngle;

  /// 颜色停止点
  final List<double>? stops;

  /// 平铺模式
  final TileMode tileMode;

  /// 容器宽度
  final double? width;

  /// 容器高度
  final double? height;

  /// 内边距
  final EdgeInsetsGeometry? padding;

  /// 外边距
  final EdgeInsetsGeometry? margin;

  /// 边框圆角
  final BorderRadiusGeometry? borderRadius;

  /// 边框
  final BoxBorder? border;

  /// 阴影
  final List<BoxShadow>? boxShadow;

  /// 是否用作渐变文字（true）还是渐变背景（false）
  final bool isGradientText;

  /// 文字对齐方式
  final TextAlign? textAlign;

  /// 文字最大行数
  final int? maxLines;

  /// 文字溢出处理
  final TextOverflow? overflow;

  const GradientWidget({
    Key? key,
    this.child,
    this.text,
    this.textStyle,
    required this.colors,
    this.gradientType = GradientType.linear,
    this.begin = Alignment.centerLeft,
    this.end = Alignment.centerRight,
    this.center = Alignment.center,
    this.radius = 0.5,
    this.sweepCenter = Alignment.center,
    this.startAngle = 0.0,
    this.endAngle = 6.28318530718, // 2π
    this.stops,
    this.tileMode = TileMode.clamp,
    this.width,
    this.height,
    this.padding,
    this.margin,
    this.borderRadius,
    this.border,
    this.boxShadow,
    this.isGradientText = false,
    this.textAlign,
    this.maxLines,
    this.overflow,
  })  : assert(colors.length >= 2, '渐变颜色至少需要2个'),
        assert(isGradientText ? text != null : child != null,
            '渐变文字模式需要提供text，渐变背景模式需要提供child'),
        super(key: key);

  /// 创建渐变对象
  Gradient _createGradient() {
    switch (gradientType) {
      case GradientType.linear:
        return LinearGradient(
          colors: colors,
          begin: begin,
          end: end,
          stops: stops,
          tileMode: tileMode,
        );
      case GradientType.radial:
        return RadialGradient(
          colors: colors,
          center: center,
          radius: radius,
          stops: stops,
          tileMode: tileMode,
        );
      case GradientType.sweep:
        return SweepGradient(
          colors: colors,
          center: sweepCenter,
          startAngle: startAngle,
          endAngle: endAngle,
          stops: stops,
          tileMode: tileMode,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final gradient = _createGradient();

    if (isGradientText) {
      // 渐变文字模式
      return Container(
        width: width,
        height: height,
        padding: padding,
        margin: margin,
        child: ShaderMask(
          shaderCallback: (bounds) => gradient.createShader(bounds),
          child: Text(
            text!,
            style: (textStyle ?? const TextStyle()).copyWith(
              color: Colors.white,
            ),
            textAlign: textAlign,
            maxLines: maxLines,
            overflow: overflow,
          ),
        ),
      );
    } else {
      // 渐变背景模式
      return Container(
        width: width,
        height: height,
        padding: padding,
        margin: margin,
        decoration: BoxDecoration(
          gradient: gradient,
          borderRadius: borderRadius,
          border: border,
          boxShadow: boxShadow,
        ),
        child: child,
      );
    }
  }
}
