# 分享组件

## 概述
提供类似iOS原生分享的底部弹窗，支持多种分享类型，采用现代化的水平排列布局。

## 功能特色
- 🎨 **水平排列UI** - 分享选项从左到右依次展示，符合用户习惯
- 📱 **iOS原生样式** - 高度还原iOS分享弹窗的视觉效果
- 🎯 **智能过滤** - 自动检测微信安装状态，显示可用分享选项
- 🎨 **精美图标** - 每个分享类型都有独特的颜色和图标
- 📦 **易于使用** - 简单的API调用，快速集成
- 🎯 **扩大点击区域** - 取消按钮点击区域更大，用户体验更佳
- 🚀 **小程序跳转** - 点击取消可跳转到指定微信小程序，功能完整

## 支持的分享类型
- **微信好友** (`ShareType.wxSession`) - 绿色微信图标
- **微信朋友圈** (`ShareType.wxTimeline`) - 橙黄色朋友圈图标
- **复制链接** (`ShareType.copyUrl`) - 橙色链接图标
- **系统分享** (`ShareType.systemShare`) - 灰色更多图标

## 快速使用

### 基本用法
```dart
import '../../components/share/index.dart';

void _showShare() {
  final shareData = ShareData(
    title: '快剪 - 剪辑快人一步',
    description: '专业的视频剪辑工具，让你的创作更精彩！',
    url: 'https://your-app-download-link.com',
    imageUrl: 'https://your-app-icon.png',
  );

  SharePopupView.show(
    context: context,
    shareData: shareData,
  );
}
```

### 自定义分享选项
```dart
SharePopupView.show(
  context: context,
  shareData: shareData,
  shareTypes: [
    ShareType.wxSession,
    ShareType.wxTimeline,
    ShareType.copyUrl,
  ], // 只显示指定的分享类型
  onShareTap: (shareType) {
    print('用户选择了: ${shareType.title}');
  },
);
```

### 处理分享回调
```dart
SharePopupView.show(
  context: context,
  shareData: shareData,
  onShareTap: (shareType) {
    switch (shareType) {
      case ShareType.wxSession:
        // 处理微信好友分享
        _shareToWechatSession();
        break;
      case ShareType.wxTimeline:
        // 处理微信朋友圈分享
        _shareToWechatTimeline();
        break;
      case ShareType.copyUrl:
        // 处理复制链接
        _copyUrlToClipboard();
        break;
      case ShareType.systemShare:
        // 处理系统分享
        _shareWithSystem();
        break;
    }
  },
);
```

## 数据模型

### ShareData
```dart
class ShareData {
  final String title;        // 分享标题
  final String description;  // 分享描述
  final String url;         // 分享链接
  final String? imageUrl;   // 分享图片URL（可选）
  final String? imagePath;  // 本地图片路径（可选）
}
```

### ShareType
```dart
enum ShareType {
  wxSession,      // 微信好友
  wxTimeline,     // 微信朋友圈
  copyUrl,        // 复制链接
  systemShare,    // 系统分享
}
```

## UI设计

### 布局规格
- **容器宽度**: 屏幕宽度
- **单个选项尺寸**: 80x100dp
- **图标大小**: 50x50dp，圆角12dp
- **水平间距**: 均匀分布 (`MainAxisAlignment.spaceEvenly`)
- **垂直边距**: 上下各20dp
- **取消按钮高度**: 46dp

### 颜色方案
- **微信**: `#1AAD19` (绿色)
- **朋友圈**: `#FFB300` (橙黄色)
- **复制链接**: `#FF8C00` (橙色)
- **更多**: `#6C7B7F` (灰色)
- **背景**: `#F5F5F5`
- **标题**: `#333333`
- **描述**: `#666666`

## 与ShareService的区别

### SharePopupView (推荐用于UI展示)
- ✅ 精美的水平排列UI
- ✅ iOS原生体验
- ✅ 自定义样式和交互
- ✅ 轻量级，专注UI展示

### ShareService (适合逻辑处理)
- ✅ 完整的分享逻辑实现
- ✅ H5调用接口支持
- ✅ 复杂的错误处理
- ✅ 网络图片下载

### 推荐搭配使用
```dart
SharePopupView.show(
  context: context,
  shareData: shareData,
  onShareTap: (shareType) {
    // 使用ShareService处理实际分享逻辑
    ShareService.instance.share(
      content: _convertToShareContent(shareData),
      platform: _convertToPlatform(shareType),
    );
  },
);
```

## 微信小程序跳转功能 🆕

### 功能描述
点击分享弹窗的"取消"按钮时，会尝试跳转到微信小程序 `gh_31dc613661b0` 的 `pages/index/index` 页面。

### 当前状态
- ✅ **UI已完成**: 取消按钮点击区域扩大到60dp，用户体验更佳
- ✅ **API已集成**: 使用官方demo的正确调用方式 `fluwx.open(target: MiniProgram(...))`
- ✅ **响应监听**: 完整实现了响应监听器，可以获得跳转结果反馈
- 🎉 **功能完成**: 微信小程序跳转功能已完全实现并可以立即使用

### 使用方法
```bash
# 功能已完成，可以直接使用！

# 1. 进入Mine页面
# 2. 点击"分享APP"按钮
# 3. 点击"取消"按钮
# 4. 会自动跳转到微信小程序 gh_31dc613661b0
```

### 控制台日志输出
```bash
# 点击取消按钮后可以看到完整的日志:
🚀 开始跳转微信小程序
🎯 目标小程序: gh_31dc613661b0
📄 目标页面: pages/index/index  
🚀 正在发送小程序跳转请求...
📤 小程序跳转请求已发送，等待响应...
🎯 小程序跳转响应: isSuccessful=true
✅ 成功跳转到微信小程序

# 然后会自动跳转到微信小程序页面
```

## 注意事项

1. **微信检测**: 组件会自动检测微信安装状态，未安装时隐藏微信相关选项
2. **图标资源**: 已使用精美的PNG图标，位于 `asset/images/login/` 目录
3. **权限要求**: 系统分享可能需要网络和存储权限
4. **iOS适配**: 在iOS上使用时，请确保Info.plist中配置了必要的URL Schemes
5. **小程序跳转**: 功能已实现但需升级fluwx版本，详见 `WECHAT_MINIPROGRAM_TODO.md`
6. **点击区域**: 取消按钮已扩大到60dp高度，提供更好的点击体验

## 自定义开发

### 添加新的分享类型
1. 在 `ShareType` 枚举中添加新类型
2. 在 `ShareTypeExtension` 中添加对应的图标和标题
3. 在 `_getIconBackgroundColor` 中添加颜色配置
4. 在 `_getDefaultIcon` 中添加默认图标

### 修改UI样式
主要的样式配置位于 `_buildShareGrid` 和 `_buildShareButton` 方法中，可以根据设计需求调整：
- 选项尺寸和间距
- 图标大小和样式
- 颜色主题
- 动画效果

## 版本历史
- v1.0 - 初始版本，网格布局
- v2.0 - 更新为水平排列布局，优化UI设计
- v2.1 - 修复图标显示和颜色配置
- v2.2 - 添加精美PNG图标资源，完善视觉效果
- v2.3 - 扩大取消按钮点击区域，添加微信小程序跳转功能（待完善）
- v2.4 - 实现fluwx微信小程序跳转框架，等待fluwx版本升级（当前5.7.0不支持）
- v2.5 - 🆕 发现可用的fluwx API，创建集成指导，只需简单填入代码即可完成功能
- **v3.0** - 🎉 **完全实现微信小程序跳转功能！** 使用官方demo的正确API，添加响应监听器，功能完整可用

## 技术支持
如有问题或建议，请联系开发团队。 