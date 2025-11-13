import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:fluwx/fluwx.dart';
import 'dart:typed_data';

/// 分享平台枚举
enum SharePlatform {
  wechat, // 微信好友
  wechatMoments, // 微信朋友圈
  wechatFavorite, // 微信收藏
  system, // 系统分享
}

/// 分享内容类型
enum ShareContentType {
  text, // 纯文本
  webUrl, // 网页链接
  imageText, // 图文混合
}

/// 分享内容数据类
class ShareContent {
  final ShareContentType type;
  final String? text;
  final String? imageUrl;
  final String? webUrl;
  final String? title;
  final String? description;

  ShareContent({
    required this.type,
    this.text,
    this.imageUrl,
    this.webUrl,
    this.title,
    this.description,
  });

  Map<String, dynamic> toJson() {
    return {
      'type': type.name,
      'text': text,
      'imageUrl': imageUrl,
      'webUrl': webUrl,
      'title': title,
      'description': description,
    };
  }

  factory ShareContent.fromJson(Map<String, dynamic> json) {
    return ShareContent(
      type: ShareContentType.values.firstWhere(
        (e) => e.name == json['type'],
        orElse: () => ShareContentType.text,
      ),
      text: json['text'],
      imageUrl: json['imageUrl'],
      webUrl: json['webUrl'],
      title: json['title'],
      description: json['description'],
    );
  }
}

/// 分享结果
class ShareResult {
  final bool success;
  final String message;
  final String? errorCode;

  ShareResult({required this.success, required this.message, this.errorCode});

  Map<String, dynamic> toJson() {
    return {'success': success, 'message': message, 'errorCode': errorCode};
  }
}

/// 分享服务 - 统一分享接口
class ShareService {
  static final ShareService _instance = ShareService._internal();
  static ShareService get instance => _instance;
  ShareService._internal();

  // fluwx实例
  final Fluwx _fluwx = Fluwx();

  /// 日志打印
  void _log(String message, [dynamic error]) {
    print('[ShareService] $message${error != null ? ' - Error: $error' : ''}');
  }

  // ============= H5调用接口 =============

  /// H5调用：检查微信是否可用
  Future<Map<String, dynamic>> checkWeChatAvailable() async {
    try {
      final bool isInstalled = await _fluwx.isWeChatInstalled;
      return {
        'available': isInstalled,
        'message': isInstalled ? '微信可用' : '微信未安装',
      };
    } catch (e) {
      _log('检查微信状态失败', e);
      return {'available': false, 'message': '检查微信状态失败: $e'};
    }
  }

  /// H5调用：系统分享
  Future<Map<String, dynamic>> shareToSystem(
    Map<String, dynamic> params,
  ) async {
    try {
      final content = ShareContent.fromJson(params);
      final result = await _shareWithSystem(content);
      return {
        'success': result,
        'message': result ? '分享成功' : '分享失败',
        'platform': 'system',
      };
    } catch (e) {
      _log('系统分享失败', e);
      return {'success': false, 'message': '系统分享失败: $e', 'platform': 'system'};
    }
  }

  /// H5调用：微信好友分享
  Future<Map<String, dynamic>> shareToWeChatSession(
    Map<String, dynamic> params,
  ) async {
    try {
      final content = ShareContent.fromJson(params);
      final result = await _shareToWeChatSession(content);
      return result.toJson();
    } catch (e) {
      _log('微信好友分享失败', e);
      return ShareResult(
        success: false,
        message: '微信好友分享失败: $e',
        errorCode: 'WECHAT_SESSION_ERROR',
      ).toJson();
    }
  }

  /// H5调用：微信朋友圈分享
  Future<Map<String, dynamic>> shareToWeChatTimeline(
    Map<String, dynamic> params,
  ) async {
    try {
      final content = ShareContent.fromJson(params);
      final result = await _shareToWeChatTimeline(content);
      return result.toJson();
    } catch (e) {
      _log('微信朋友圈分享失败', e);
      return ShareResult(
        success: false,
        message: '微信朋友圈分享失败: $e',
        errorCode: 'WECHAT_TIMELINE_ERROR',
      ).toJson();
    }
  }

  /// H5调用：显示分享选择器
  Future<Map<String, dynamic>> showShareSelector(
    BuildContext context,
    Map<String, dynamic> params,
  ) async {
    try {
      final content = ShareContent.fromJson(params);
      final platforms = (params['platforms'] as List<dynamic>?)
              ?.map(
                (p) => SharePlatform.values.firstWhere(
                  (e) => e.name == p,
                  orElse: () => SharePlatform.system,
                ),
              )
              .toList() ??
          [
            SharePlatform.wechat,
            SharePlatform.wechatMoments,
            SharePlatform.system,
          ];

      await showShareOptions(context, content: content, platforms: platforms);
      return {'success': true, 'message': '显示分享选择器'};
    } catch (e) {
      _log('显示分享选择器失败', e);
      return {'success': false, 'message': '显示分享选择器失败: $e'};
    }
  }

  // ============= 内部实现 =============

  /// 系统分享实现
  Future<bool> _shareWithSystem(ShareContent content) async {
    try {
      String shareText = '';

      switch (content.type) {
        case ShareContentType.text:
          shareText = content.text ?? '';
          break;
        case ShareContentType.webUrl:
          shareText =
              '${content.title ?? '分享'}\n${content.description ?? ''}\n${content.webUrl ?? ''}';
          break;
        case ShareContentType.imageText:
          shareText =
              '${content.title ?? ''}\n${content.text ?? ''}\n${content.webUrl ?? ''}';
          break;
      }

      if (shareText.isNotEmpty) {
        await Share.share(shareText);
        _log('系统分享成功: $shareText');
        return true;
      }

      _log('系统分享内容为空');
      return false;
    } catch (e) {
      _log('系统分享失败', e);
      return false;
    }
  }

  /// 微信好友分享实现
  Future<ShareResult> _shareToWeChatSession(ShareContent content) async {
    try {
      // 检查微信是否安装
      if (!await _fluwx.isWeChatInstalled) {
        return ShareResult(
          success: false,
          message: '微信未安装',
          errorCode: 'WECHAT_NOT_INSTALLED',
        );
      }

      // 根据内容类型分享
      bool result = false;
      switch (content.type) {
        case ShareContentType.text:
          result = await _shareTextToWeChat(content, WeChatScene.session);
          break;
        case ShareContentType.webUrl:
          result = await _shareWebPageToWeChat(content, WeChatScene.session);
          break;
        case ShareContentType.imageText:
          result = await _shareWebPageToWeChat(content, WeChatScene.session);
          break;
      }

      return ShareResult(
        success: result,
        message: result ? '微信好友分享成功' : '微信好友分享失败',
      );
    } catch (e) {
      _log('微信好友分享异常', e);
      return ShareResult(
        success: false,
        message: '微信好友分享异常: $e',
        errorCode: 'WECHAT_SESSION_EXCEPTION',
      );
    }
  }

  /// 微信朋友圈分享实现
  Future<ShareResult> _shareToWeChatTimeline(ShareContent content) async {
    try {
      // 检查微信是否安装
      if (!await _fluwx.isWeChatInstalled) {
        return ShareResult(
          success: false,
          message: '微信未安装',
          errorCode: 'WECHAT_NOT_INSTALLED',
        );
      }

      // 朋友圈不支持纯文本分享
      if (content.type == ShareContentType.text) {
        return ShareResult(
          success: false,
          message: '朋友圈不支持纯文本分享',
          errorCode: 'TIMELINE_NO_TEXT',
        );
      }

      // 根据内容类型分享
      bool result = false;
      switch (content.type) {
        case ShareContentType.webUrl:
          result = await _shareWebPageToWeChat(content, WeChatScene.timeline);
          break;
        case ShareContentType.imageText:
          result = await _shareWebPageToWeChat(content, WeChatScene.timeline);
          break;
        case ShareContentType.text:
          // 已在上面处理
          break;
      }

      return ShareResult(
        success: result,
        message: result ? '朋友圈分享成功' : '朋友圈分享失败',
      );
    } catch (e) {
      _log('朋友圈分享异常', e);
      return ShareResult(
        success: false,
        message: '朋友圈分享异常: $e',
        errorCode: 'WECHAT_TIMELINE_EXCEPTION',
      );
    }
  }

  /// 微信文本分享
  Future<bool> _shareTextToWeChat(
    ShareContent content,
    WeChatScene scene,
  ) async {
    try {
      final model = WeChatShareTextModel(
        content.text ?? '',
        scene: scene,
      );

      final result = await _fluwx.share(model);
      _log('微信文本分享结果: $result');
      return result;
    } catch (e) {
      _log('微信文本分享失败', e);
      return false;
    }
  }

  /// 微信网页分享
  Future<bool> _shareWebPageToWeChat(
    ShareContent content,
    WeChatScene scene,
  ) async {
    try {
      final model = WeChatShareWebPageModel(
        content.webUrl ?? '',
        title: content.title ?? '分享',
        description: content.description ?? '',
        scene: scene,
      );

      final result = await _fluwx.share(model);
      _log('微信网页分享结果: $result');
      return result;
    } catch (e) {
      _log('微信网页分享失败', e);
      return false;
    }
  }

  // ============= 兼容接口（原有UI调用） =============

  /// 检查微信是否安装（兼容接口）
  Future<bool> isWechatInstalled() async {
    try {
      return await _fluwx.isWeChatInstalled;
    } catch (e) {
      _log('检查微信安装状态失败', e);
      return false;
    }
  }

  /// 通用分享接口（兼容接口）
  Future<bool> share({
    required ShareContent content,
    required SharePlatform platform,
  }) async {
    try {
      switch (platform) {
        case SharePlatform.wechat:
          final result = await _shareToWeChatSession(content);
          return result.success;
        case SharePlatform.wechatMoments:
          final result = await _shareToWeChatTimeline(content);
          return result.success;
        case SharePlatform.wechatFavorite:
          // 微信收藏暂时使用好友分享
          final result = await _shareToWeChatSession(content);
          return result.success;
        case SharePlatform.system:
          return await _shareWithSystem(content);
      }
    } catch (e) {
      _log('分享失败', e);
      return false;
    }
  }

  /// 显示分享选项对话框
  Future<void> showShareOptions(
    BuildContext context, {
    required ShareContent content,
    List<SharePlatform> platforms = const [
      SharePlatform.wechat,
      SharePlatform.wechatMoments,
      SharePlatform.system,
    ],
  }) async {
    final bool wechatInstalled = await isWechatInstalled();

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
          ),
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            SizedBox(height: 16),
            const Text(
              '选择分享方式',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            ...platforms.map((platform) {
              // 如果微信未安装，过滤掉微信相关选项
              if (!wechatInstalled && platform != SharePlatform.system) {
                return const SizedBox.shrink();
              }

              return Container(
                margin: EdgeInsets.symmetric(vertical: 4),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey[200]!),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: ListTile(
                  leading: Icon(
                    _getPlatformIcon(platform),
                    color: _getPlatformColor(platform),
                  ),
                  title: Text(
                    _getPlatformName(platform),
                    style: TextStyle(fontWeight: FontWeight.w500),
                  ),
                  trailing: Icon(Icons.arrow_forward_ios, size: 16),
                  onTap: () async {
                    Navigator.pop(context);
                    final success =
                        await share(content: content, platform: platform);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(success ? '分享成功' : '分享失败'),
                          backgroundColor: success ? Colors.green : Colors.red,
                        ),
                      );
                    }
                  },
                ),
              );
            }).toList(),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              child: TextButton(
                onPressed: () => Navigator.pop(context),
                style: TextButton.styleFrom(
                  backgroundColor: Colors.grey[100],
                  padding: EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const Text(
                  '取消',
                  style: TextStyle(color: Colors.grey, fontSize: 16),
                ),
              ),
            ),
            SizedBox(height: MediaQuery.of(context).padding.bottom),
          ],
        ),
      ),
    );
  }

  /// 复制到剪贴板
  Future<bool> copyToClipboard(String text) async {
    try {
      await Clipboard.setData(ClipboardData(text: text));
      return true;
    } catch (e) {
      _log('复制到剪贴板失败', e);
      return false;
    }
  }

  /// 快速分享文本
  Future<bool> quickShareText(String text, {SharePlatform? platform}) async {
    final ShareContent content = ShareContent(
      type: ShareContentType.text,
      text: text,
    );

    return await share(
      content: content,
      platform: platform ?? SharePlatform.system,
    );
  }

  /// 快速分享网页
  Future<bool> quickShareWebpage(
    String url, {
    String? title,
    String? description,
    SharePlatform? platform,
  }) async {
    final ShareContent content = ShareContent(
      type: ShareContentType.webUrl,
      webUrl: url,
      title: title,
      description: description,
    );

    return await share(
      content: content,
      platform: platform ?? SharePlatform.system,
    );
  }

  /// 获取平台图标
  IconData _getPlatformIcon(SharePlatform platform) {
    switch (platform) {
      case SharePlatform.wechat:
        return Icons.chat;
      case SharePlatform.wechatMoments:
        return Icons.public;
      case SharePlatform.wechatFavorite:
        return Icons.favorite;
      case SharePlatform.system:
        return Icons.share;
    }
  }

  /// 获取平台颜色
  Color _getPlatformColor(SharePlatform platform) {
    switch (platform) {
      case SharePlatform.wechat:
        return Color(0xFF1AAD19); // 微信绿
      case SharePlatform.wechatMoments:
        return Color(0xFF1AAD19); // 微信绿
      case SharePlatform.wechatFavorite:
        return Color(0xFFFF6B6B); // 红色
      case SharePlatform.system:
        return Color(0xFF007AFF); // 蓝色
    }
  }

  /// 获取平台名称
  String _getPlatformName(SharePlatform platform) {
    switch (platform) {
      case SharePlatform.wechat:
        return '微信好友';
      case SharePlatform.wechatMoments:
        return '微信朋友圈';
      case SharePlatform.wechatFavorite:
        return '微信收藏';
      case SharePlatform.system:
        return '更多';
    }
  }
}
