/// 分享类型枚举
enum ShareType {
  wxSession, // 微信好友
  wxTimeline, // 朋友圈
  copyUrl, // 复制链接
  systemShare, // 系统分享
}

extension ShareTypeExtension on ShareType {
  /// 获取图标路径 (使用项目中已有的资源)
  String get iconPath {
    switch (this) {
      case ShareType.wxSession:
        return 'asset/images/login/share_session.png';
      case ShareType.wxTimeline:
        return 'asset/images/login/share_wxtime.png';
      case ShareType.copyUrl:
        return 'asset/images/login/share_copy.png';
      case ShareType.systemShare:
        return 'asset/images/login/share_more.png';
    }
  }

  /// 获取标题 (按照iOS设计)
  String get title {
    switch (this) {
      case ShareType.wxSession:
        return '微信';
      case ShareType.wxTimeline:
        return '朋友圈';
      case ShareType.copyUrl:
        return '复制链接';
      case ShareType.systemShare:
        return '更多';
    }
  }
}

/// 分享数据模型
class ShareData {
  final String title;
  final String description;
  final String url;
  final String? imageUrl;
  final String? imagePath;

  const ShareData({
    required this.title,
    required this.description,
    required this.url,
    this.imageUrl,
    this.imagePath,
  });
}
