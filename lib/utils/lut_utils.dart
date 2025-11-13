import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

/// LUT 工具类，用于解析 .cube 文件并转换为着色器可用的格式
class LUTUtils {
  /// 解析 .cube 文件
  static Future<LUTData?> parseCubeFile(String filePath) async {
    try {
      final file = File(filePath);
      if (!await file.exists()) {
        print('LUT 文件不存在: $filePath');
        return null;
      }

      final lines = await file.readAsLines();
      int lutSize = 33; // 默认大小
      List<double> lutData = [];

      for (String line in lines) {
        final trimmedLine = line.trim();
        
        // 跳过注释行
        if (trimmedLine.startsWith('#') || trimmedLine.isEmpty) {
          continue;
        }

        // 解析 LUT 大小
        if (trimmedLine.startsWith('LUT_3D_SIZE')) {
          final parts = trimmedLine.split(' ');
          if (parts.length >= 2) {
            lutSize = int.tryParse(parts[1]) ?? 33;
          }
          continue;
        }

        // 解析数据点
        final parts = trimmedLine.split(' ');
        if (parts.length >= 3) {
          final r = double.tryParse(parts[0]);
          final g = double.tryParse(parts[1]);
          final b = double.tryParse(parts[2]);
          
          if (r != null && g != null && b != null) {
            lutData.addAll([r, g, b]);
          }
        }
      }

      print('解析 LUT 文件成功: 大小=${lutSize}, 数据点=${lutData.length / 3}');
      
      return LUTData(
        size: lutSize,
        data: lutData,
      );
    } catch (e) {
      print('解析 LUT 文件失败: $e');
      return null;
    }
  }

  /// 将 LUT 数据转换为 3D 纹理
  static Future<ui.Image?> createLUT3DTexture(LUTData lutData) async {
    try {
      final size = lutData.size;
      final data = lutData.data;
      
      // 创建 RGBA 像素数据
      final pixelData = Uint8List(size * size * size * 4);
      
      for (int i = 0; i < data.length; i += 3) {
        final index = (i ~/ 3) * 4;
        if (index + 3 < pixelData.length) {
          pixelData[index] = (data[i] * 255).clamp(0, 255).toInt();     // R
          pixelData[index + 1] = (data[i + 1] * 255).clamp(0, 255).toInt(); // G
          pixelData[index + 2] = (data[i + 2] * 255).clamp(0, 255).toInt(); // B
          pixelData[index + 3] = 255; // A
        }
      }

      // 将 3D LUT 数据转换为 2D 纹理
      // 使用水平排列的方式: 每个 Z 切片作为一行
      final textureWidth = size * size;
      final textureHeight = size;
      final textureData = Uint8List(textureWidth * textureHeight * 4);

      for (int z = 0; z < size; z++) {
        for (int y = 0; y < size; y++) {
          for (int x = 0; x < size; x++) {
            // 3D 索引到 1D 索引
            final lutIndex = (z * size * size + y * size + x) * 4;
            
            // 2D 纹理坐标
            final texX = z * size + x;
            final texY = y;
            final texIndex = (texY * textureWidth + texX) * 4;

            if (lutIndex + 3 < pixelData.length && texIndex + 3 < textureData.length) {
              textureData[texIndex] = pixelData[lutIndex];
              textureData[texIndex + 1] = pixelData[lutIndex + 1];
              textureData[texIndex + 2] = pixelData[lutIndex + 2];
              textureData[texIndex + 3] = pixelData[lutIndex + 3];
            }
          }
        }
      }

      // 创建图像
      final completer = Completer<ui.Image>();
      ui.decodeImageFromPixels(
        textureData,
        textureWidth,
        textureHeight,
        ui.PixelFormat.rgba8888,
        (ui.Image image) {
          completer.complete(image);
        },
      );

      return await completer.future;
    } catch (e) {
      print('创建 LUT 纹理失败: $e');
      return null;
    }
  }
}

/// LUT 数据结构
class LUTData {
  final int size;
  final List<double> data;

  LUTData({
    required this.size,
    required this.data,
  });
}