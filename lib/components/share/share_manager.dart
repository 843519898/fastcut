import 'package:flutter/services.dart';
import 'package:fluwx/fluwx.dart' as fluwx;
import 'share_types.dart';
import '../../services/share_service.dart';
import 'package:fluttertoast/fluttertoast.dart';

class ShareManager {
  /// 执行分享
  static Future<void> share(ShareType shareType, ShareData shareData) async {
    try {
      switch (shareType) {
        case ShareType.wxSession:
          await _shareToWechatSession(shareData);
          break;
        case ShareType.wxTimeline:
          await _shareToWechatTimeline(shareData);
          break;
        case ShareType.copyUrl:
          await _copyUrl(shareData.url);
          break;
        case ShareType.systemShare:
          await _systemShare(shareData);
          break;
      }
    } catch (e) {
      print('分享失败: $e');
      // 这里可以添加错误处理，比如显示toast
    }
  }

  /// 分享到微信好友
  static Future<void> _shareToWechatSession(ShareData shareData) async {
    try {
      print('开始微信好友分享: ${shareData.title}');
      final shareContent = _convertToShareContent(shareData);
      final result = await ShareService.instance.share(
        content: shareContent,
        platform: SharePlatform.wechat,
      );
      if (result) {
        print('微信好友分享成功');
      } else {
        print('微信好友分享失败');
      }
    } catch (e) {
      print('微信好友分享异常: $e');
    }
  }

  /// 分享到微信朋友圈
  static Future<void> _shareToWechatTimeline(ShareData shareData) async {
    try {
      print('开始微信朋友圈分享: ${shareData.title}');
      final shareContent = _convertToShareContent(shareData);
      final result = await ShareService.instance.share(
        content: shareContent,
        platform: SharePlatform.wechatMoments,
      );
      if (result) {
        print('微信朋友圈分享成功');
      } else {
        print('微信朋友圈分享失败');
      }
    } catch (e) {
      print('微信朋友圈分享异常: $e');
    }
  }

  /// 复制链接
  static Future<void> _copyUrl(String url) async {
    try {
      print('开始复制链接: $url');
      await Clipboard.setData(ClipboardData(text: url));
      print('链接已复制到剪贴板: $url');
      Fluttertoast.showToast(msg: '链接已复制到剪贴板');
    } catch (e) {
      print('复制链接失败: $e');
    }
  }

  /// 系统分享
  static Future<void> _systemShare(ShareData shareData) async {
    try {
      print('开始系统分享: ${shareData.title}');
      final shareContent = _convertToShareContent(shareData);
      final result = await ShareService.instance.share(
        content: shareContent,
        platform: SharePlatform.system,
      );
      if (result) {
        print('系统分享成功');
      } else {
        print('系统分享失败');
      }
    } catch (e) {
      print('系统分享异常: $e');
    }
  }

  /// 检查微信是否已安装
  static Future<bool> checkWeChatInstalled() async {
    try {
      final fluwxInstance = fluwx.Fluwx();
      return await fluwxInstance.isWeChatInstalled;
    } catch (e) {
      print('检查微信安装状态失败: $e');
      return false;
    }
  }

  /// 将ShareData转换为ShareContent
  static ShareContent _convertToShareContent(ShareData shareData) {
    return ShareContent(
      type: ShareContentType.webUrl, // 默认使用网页类型
      title: shareData.title,
      description: shareData.description,
      webUrl: shareData.url,
      imageUrl: shareData.imageUrl,
    );
  }
}
