import 'package:flutter/material.dart';

/// 字体管理器 - 负责管理自定义字体
class FontManager {
  /// 检查字体是否可用
  /// [fontId] 字体文件名称（不包含.ttf扩展名）
  static bool isFontAvailable(String fontId) {
    if (fontId.isEmpty) return false;
    
    // 检查字体是否在预定义的字体列表中
    final availableFonts = [
      'pingfangregular',
      'a134300335ac14adda1876c146ee56297',
      'a26ff745be97747f2a8e7328d2c571f26',
      'a298bbb70d82a4f13be7d31bade3d0d78',
      'a29c26f39e418481090619fd5c7a16341',
      'a3e77d1fe14014361b9a5f01031c53ec7',
      'a83f088de3fdf4a81921ad34b4f18337e',
      'a88ee3cb17ffa4e3fa736d3a4ef69d68f',
      'a989bd74852a348e292ca1d3922de5aa0',
      'aabecdc31f8ed42bfa01f83354f23223f',
      'ab9151ff4fa56422bbf4efc8378f72bed',
      'ac4112fe7e43c46fca25411dfa1bb3caa',
      'ac447d171cde94289a43c24a5d5fc20d7',
      'acb69b6b1490c4f28b3247e4bb8a43ca1',
      'af43fb34dc96c48489f2632bdde43d158',
      'af76fb380efa047dfb404d89d19f73c2c',
    ];
    
    return availableFonts.contains(fontId);
  }

  /// 获取字体名称（用于TextStyle的fontFamily）
  static String? getFontFamily(String fontId) {
    if (isFontAvailable(fontId)) {
      return fontId;
    }
    return null;
  }

  /// 获取所有可用字体列表
  static List<String> get availableFonts => [
    'pingfangregular',
    'a134300335ac14adda1876c146ee56297',
    'a26ff745be97747f2a8e7328d2c571f26',
    'a298bbb70d82a4f13be7d31bade3d0d78',
    'a29c26f39e418481090619fd5c7a16341',
    'a3e77d1fe14014361b9a5f01031c53ec7',
    'a83f088de3fdf4a81921ad34b4f18337e',
    'a88ee3cb17ffa4e3fa736d3a4ef69d68f',
    'a989bd74852a348e292ca1d3922de5aa0',
    'aabecdc31f8ed42bfa01f83354f23223f',
    'ab9151ff4fa56422bbf4efc8378f72bed',
    'ac4112fe7e43c46fca25411dfa1bb3caa',
    'ac447d171cde94289a43c24a5d5fc20d7',
    'acb69b6b1490c4f28b3247e4bb8a43ca1',
    'af43fb34dc96c48489f2632bdde43d158',
    'af76fb380efa047dfb404d89d19f73c2c',
  ];
} 