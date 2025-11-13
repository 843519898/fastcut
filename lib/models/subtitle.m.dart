import 'package:flutter/material.dart';

class Subtitle {
  final int index;
  final Duration start;
  final Duration end;
  final String text;

  Subtitle({
    required this.index,
    required this.start,
    required this.end,
    required this.text,
  });

  /// 判断给定时间是否在字幕显示时间范围内
  bool isTimeInRange(Duration position) {
    return position >= start && position <= end;
  }

  /// 从SRT格式的时间字符串解析Duration
  /// 例如: "00:00:01,000" -> Duration
  static Duration parseDuration(String time) {
    try {
      final parts = time.split(',');
      final timeParts = parts[0].split(':');
      final milliseconds = int.parse(parts[1]);
      
      final hours = int.parse(timeParts[0]);
      final minutes = int.parse(timeParts[1]);
      final seconds = int.parse(timeParts[2]);

      return Duration(
        hours: hours,
        minutes: minutes,
        seconds: seconds,
        milliseconds: milliseconds,
      );
    } catch (e) {
      print('解析字幕时间出错: $e');
      return Duration.zero;
    }
  }

  /// 解析SRT文件内容
  static List<Subtitle> parseSrt(String content) {
    try {
      final subtitles = <Subtitle>[];
      final blocks = content.trim().split('\n\n');

      for (final block in blocks) {
        final lines = block.split('\n');
        if (lines.length < 3) continue;

        final index = int.tryParse(lines[0]) ?? 0;
        final times = lines[1].split(' --> ');
        if (times.length != 2) continue;

        final start = parseDuration(times[0]);
        final end = parseDuration(times[1]);
        final text = lines.sublist(2).join('\n');

        subtitles.add(Subtitle(
          index: index,
          start: start,
          end: end,
          text: text,
        ));
      }

      return subtitles;
    } catch (e) {
      print('解析SRT文件出错: $e');
      return [];
    }
  }

  /// 将Subtitle对象转换为Map，便于序列化和传输
  Map<String, dynamic> toJson() {
    // Duration类型转为字符串，格式为"HH:mm:ss,SSS"
    String formatDuration(Duration d) {
      String twoDigits(int n) => n.toString().padLeft(2, '0');
      String threeDigits(int n) => n.toString().padLeft(3, '0');
      final hours = twoDigits(d.inHours);
      final minutes = twoDigits(d.inMinutes.remainder(60));
      final seconds = twoDigits(d.inSeconds.remainder(60));
      final milliseconds = threeDigits(d.inMilliseconds.remainder(1000));
      return '$hours:$minutes:$seconds,$milliseconds';
    }

    return {
      'index': index,
      'start': formatDuration(start), // 转为字符串
      'end': formatDuration(end),     // 转为字符串
      'text': text,
    };
  }
}

/// 字幕轮廓配置
class SubtitleOutline {
  final Color color;
  final double width;

  SubtitleOutline({
    required this.color,
    required this.width,
  });

  /// 从JSON数据创建轮廓配置
  factory SubtitleOutline.fromJson(Map<String, dynamic> json) {
    return SubtitleOutline(
      color: _parseColor(json['color']),
      width: (json['width'] ?? 1.0).toDouble(),
    );
  }

  /// 解析颜色字符串 (支持十六进制格式)
  static Color _parseColor(dynamic colorValue) {
    try {
      if (colorValue is String) {
        // 处理十六进制颜色格式 "#RRGGBB" 或 "#RRGGBBAA"
        if (colorValue.startsWith('#')) {
          String hex = colorValue.substring(1);
          if (hex.length == 6) {
            hex = 'FF$hex'; // 添加不透明度
          }
          return Color(int.parse(hex, radix: 16));
        }
      }
      // 默认返回白色
      return Colors.white;
    } catch (e) {
      print('解析颜色失败: $colorValue, 错误: $e');
      return Colors.white;
    }
  }
}

/// 字幕字体配置
class SubtitleFontConfig {
  final String fontId; // 对应asset/fonts目录中的字体文件名
  final Color color;
  final SubtitleOutline? outline;

  SubtitleFontConfig({
    required this.fontId,
    required this.color,
    this.outline,
  });

  /// 从JSON数据创建字体配置
  factory SubtitleFontConfig.fromJson(Map<String, dynamic> json) {
    return SubtitleFontConfig(
      fontId: json['id'] ?? '',
      color: SubtitleOutline._parseColor(json['color']),
      outline: json['outline1'] != null 
          ? SubtitleOutline.fromJson(json['outline1']) 
          : null,
    );
  }

  /// 获取字体文件路径
  String get fontPath => 'asset/fonts/$fontId';
} 