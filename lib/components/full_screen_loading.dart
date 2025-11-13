import 'package:flutter/material.dart';

/// 全屏加载组件，使用Overlay实现，支持全局调用和关闭。
/// 使用方法：
///   FullScreenLoading.show(context, text: '加载中...');
///   FullScreenLoading.hide(context);
class FullScreenLoading {
  static OverlayEntry? _overlayEntry;

  /// 显示全屏加载
  /// [context] 当前上下文
  /// [text] 可选，加载提示文字
  static void show(BuildContext context, {String text = '加载中...'}) {
    try {
      // 如果已存在加载层，先移除
      hide(context);
      _overlayEntry = OverlayEntry(
        builder: (context) => _FullScreenLoadingWidget(text: text),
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
        _overlayEntry?.remove();
        _overlayEntry = null;
        print('FullScreenLoading: 隐藏全屏加载');
      }
    } catch (e) {
      print('FullScreenLoading.hide 异常: ' + e.toString());
    }
  }
}

/// 内部Widget，显示全屏遮罩和加载动画
class _FullScreenLoadingWidget extends StatelessWidget {
  final String text;
  const _FullScreenLoadingWidget({Key? key, required this.text}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withOpacity(0.35), // 半透明遮罩
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              strokeWidth: 3.0,
            ),
            SizedBox(height: 16),
            Text(
              text,
              style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }
} 