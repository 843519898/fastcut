import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_module/utils/lut_utils.dart';

/// 实时 LUT 滤镜 Widget
class LUTFilterWidget extends StatefulWidget {
  final Widget child;
  final String? lutPath;
  final double intensity;

  const LUTFilterWidget({
    super.key,
    required this.child,
    this.lutPath,
    this.intensity = 1.0,
  });

  @override
  State<LUTFilterWidget> createState() => _LUTFilterWidgetState();
}

class _LUTFilterWidgetState extends State<LUTFilterWidget> {
  LUTData? _lutData;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadLUT();
  }

  @override
  void didUpdateWidget(LUTFilterWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.lutPath != widget.lutPath) {
      _loadLUT();
    }
  }

  Future<void> _loadLUT() async {
    if (widget.lutPath == null || widget.lutPath!.isEmpty) {
      setState(() {
        _lutData = null;
        _isLoading = false;
      });
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final lutData = await LUTUtils.parseCubeFile(widget.lutPath!);
      if (mounted) {
        setState(() {
          _lutData = lutData;
          _isLoading = false;
        });
      }
    } catch (e) {
      print('加载 LUT 失败: $e');
      if (mounted) {
        setState(() {
          _lutData = null;
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading || widget.intensity <= 0 || _lutData == null) {
      return widget.child;
    }

    // 使用透明度叠加方式应用滤镜，而不是直接修改颜色强度
    return Stack(
      fit: StackFit.passthrough,
      children: [
        // 底层原始视频
        widget.child,
        
        // 叠加一层带有滤镜效果但透明度可调的图层
        Positioned.fill(
          child: Opacity(
            opacity: widget.intensity, // 使用intensity直接控制透明度
            child: ColorFiltered(
              colorFilter: _createLUTColorFilter(_lutData!, 1.0), // 滤镜本身始终使用100%强度
              child: widget.child,
            ),
          ),
        ),
      ],
    );
  }

  ColorFilter _createLUTColorFilter(LUTData lutData, double intensity) {
    final data = lutData.data;
    double totalR = 0, totalG = 0, totalB = 0;
    int count = 0;

    // 分析 LUT 数据特征
    for (int i = 0; i < data.length; i += 3) {
      if (i + 2 < data.length) {
        totalR += data[i];
        totalG += data[i + 1];
        totalB += data[i + 2];
        count++;
      }
    }

    if (count == 0) {
      return const ColorFilter.mode(Colors.transparent, BlendMode.color);
    }

    final avgR = totalR / count;
    final avgG = totalG / count;
    final avgB = totalB / count;

    // 计算颜色调整参数
    final contrast = 1.0 + (avgB - 0.5) * 0.5;
    final saturation = 1.0 + (avgG - 0.5) * 0.3;
    final brightness = 1.0 + (avgR - 0.5) * 0.2;

    // 创建颜色矩阵
    final adjustedIntensity = intensity.clamp(0.0, 1.0);
    final List<double> matrix = List.filled(20, 0.0);

    // 应用对比度和饱和度
    final baseValue = contrast * saturation * adjustedIntensity;
    matrix[0] = baseValue.toDouble();  // R -> R
    matrix[6] = baseValue.toDouble();  // G -> G
    matrix[12] = baseValue.toDouble(); // B -> B
    matrix[18] = 1.0;                  // A -> A

    // 应用亮度调整
    final brightnessFactor = (brightness - 1.0) * 255 * adjustedIntensity;
    matrix[4] = (brightnessFactor * avgR).toDouble();  // 红色通道亮度
    matrix[9] = (brightnessFactor * avgG).toDouble();  // 绿色通道亮度
    matrix[14] = (brightnessFactor * avgB).toDouble(); // 蓝色通道亮度

    // 应用 LUT 特征颜色
    final dominantR = avgR > 0.5 ? 0.2 : -0.1;
    final dominantG = avgG > 0.5 ? 0.2 : -0.1;
    final dominantB = avgB > 0.5 ? 0.2 : -0.1;

    matrix[0] += (dominantR * adjustedIntensity).toDouble();
    matrix[6] += (dominantG * adjustedIntensity).toDouble();
    matrix[12] += (dominantB * adjustedIntensity).toDouble();

    return ColorFilter.matrix(matrix);
  }
}