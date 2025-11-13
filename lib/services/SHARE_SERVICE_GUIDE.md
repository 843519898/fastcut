# 分享服务移植指南 📱

这是一个独立的分享服务模块，支持微信分享、系统分享等功能，设计时考虑了易于移植到其他Flutter项目中。

## 🚀 核心特性

- ✅ **微信分享**：支持微信好友、朋友圈分享
- ✅ **系统分享**：使用系统原生分享
- ✅ **多内容类型**：支持纯文本、网页链接、图文混合
- ✅ **H5接口**：提供H5页面调用的接口
- ✅ **单例模式**：全局统一的分享服务实例
- ✅ **错误处理**：完善的错误处理和日志记录
- ✅ **UI分离**：逻辑与UI完全分离，易于移植

## 📦 依赖要求

在`pubspec.yaml`中添加以下依赖：

```yaml
dependencies:
  flutter:
    sdk: flutter
  # 分享相关依赖
  fluwx: ^5.6.0           # 微信分享SDK
  share_plus: ^10.1.2     # 系统分享
  
  # UI相关（可选，如果不使用内置UI可以移除）
  flutter_screenutil: ^5.9.3  # 屏幕适配
```

### fluwx配置

在`pubspec.yaml`中添加fluwx配置：

```yaml
# fluwx配置
fluwx:
  no_pay: false  # 根据需要配置是否支持支付
  app_id: your_wechat_app_id
  universal_link: https://your.domain.com/your_path/
```

## 📁 移植文件清单

需要复制以下文件到目标项目：

```
lib/services/
├── share_service.dart              # 核心分享服务（必须）

# 可选文件（如果需要演示页面）
lib/pages/share_demo/
├── share_demo_page.dart           # 分享功能演示页面

# 路由配置（如果需要演示页面）
- 在 route_name.dart 中添加路由名称
- 在 routes_data.dart 中添加路由定义
```

## 🔧 基本使用方法

### 1. 快速分享

```dart
import 'package:your_project/services/share_service.dart';

// 快速分享文本
await ShareService.instance.quickShareText('要分享的文本内容');

// 快速分享网页
await ShareService.instance.quickShareWebpage(
  'https://example.com',
  title: '网页标题',
  description: '网页描述',
);
```

### 2. 显示分享选择器

```dart
import 'package:your_project/services/share_service.dart';

void showShare(BuildContext context) {
  final shareContent = ShareContent(
    type: ShareContentType.webUrl,
    title: 'App标题',
    description: 'App描述',
    webUrl: 'https://your-app-download-url.com',
  );

  ShareService.instance.showShareOptions(
    context,
    content: shareContent,
    platforms: [
      SharePlatform.wechat,        // 微信好友
      SharePlatform.wechatMoments, // 微信朋友圈
      SharePlatform.system,        // 系统分享
    ],
  );
}
```

### 3. 指定平台分享

```dart
// 分享到微信好友
final success = await ShareService.instance.share(
  content: shareContent,
  platform: SharePlatform.wechat,
);

if (success) {
  print('分享成功');
} else {
  print('分享失败');
}
```

## 🎨 自定义UI

### 方法1：使用内置UI

直接调用 `showShareOptions` 方法，使用内置的分享选择器UI。

### 方法2：完全自定义UI

```dart
class CustomShareWidget extends StatelessWidget {
  final ShareContent content;
  
  const CustomShareWidget({Key? key, required this.content}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // 自定义微信分享按钮
        ElevatedButton(
          onPressed: () async {
            final success = await ShareService.instance.share(
              content: content,
              platform: SharePlatform.wechat,
            );
            // 处理分享结果
          },
          child: Text('分享到微信'),
        ),
        
        // 自定义系统分享按钮
        ElevatedButton(
          onPressed: () async {
            final success = await ShareService.instance.share(
              content: content,
              platform: SharePlatform.system,
            );
            // 处理分享结果
          },
          child: Text('更多分享'),
        ),
      ],
    );
  }
}
```

## 🌐 H5接口支持

分享服务提供了供H5页面调用的接口：

```dart
// 在WebView的JavaScriptChannel中注册
WebView(
  onWebViewCreated: (controller) {
    controller.addJavaScriptChannel(
      'ShareBridge',
      onMessageReceived: (message) async {
        final data = jsonDecode(message.message);
        
        switch (data['action']) {
          case 'checkWeChatAvailable':
            final result = await ShareService.instance.checkWeChatAvailable();
            // 返回结果给H5
            break;
            
          case 'shareToSystem':
            final result = await ShareService.instance.shareToSystem(data['params']);
            // 返回结果给H5
            break;
            
          case 'shareToWeChatSession':
            final result = await ShareService.instance.shareToWeChatSession(data['params']);
            // 返回结果给H5
            break;
        }
      },
    );
  },
)
```

## 🔄 微信SDK初始化

确保在app启动时初始化微信SDK：

```dart
// 在main.dart或app初始化时调用
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // 初始化微信SDK
  final fluwx = Fluwx();
  await fluwx.registerApi(
    appId: "your_wechat_app_id",
    universalLink: "https://your.domain.com/your_path/",
  );
  
  runApp(MyApp());
}
```

## 🛠️ 扩展功能

### 添加新的分享平台

1. 在`SharePlatform`枚举中添加新平台
2. 在`share`方法中添加处理逻辑
3. 在UI方法中添加新平台的显示

```dart
enum SharePlatform {
  wechat,
  wechatMoments,
  system,
  // 添加新平台
  newPlatform,
}

// 在ShareService的share方法中添加
case SharePlatform.newPlatform:
  return await _shareToNewPlatform(content);
```

### 添加新的内容类型

1. 在`ShareContentType`枚举中添加新类型
2. 在各分享方法中添加处理逻辑

```dart
enum ShareContentType {
  text,
  webUrl,
  imageText,
  // 添加新类型
  video,
}
```

## ⚠️ 注意事项

### 1. 微信分享配置
- 需要在微信开放平台注册应用
- iOS需要配置Universal Link
- Android需要正确的签名和包名

### 2. 权限要求
- 系统分享：无需额外权限
- 微信分享：需要微信app已安装

### 3. 错误处理
```dart
try {
  final success = await ShareService.instance.quickShareText('content');
  if (!success) {
    // 处理分享失败
    showDialog(/* 显示错误信息 */);
  }
} catch (e) {
  // 处理异常
  print('分享异常: $e');
}
```

### 4. 平台兼容性
- iOS和Android都支持
- 微信分享需要相应平台的微信app
- 系统分享使用平台原生功能

## 🧪 测试建议

1. **功能测试**：使用演示页面测试各种分享场景
2. **平台测试**：在iOS和Android设备上测试
3. **网络测试**：测试网络图片分享功能
4. **异常测试**：测试无网络、微信未安装等异常情况

## 📋 TODO清单

移植后的检查清单：

- [ ] 依赖已添加到pubspec.yaml
- [ ] fluwx配置已正确设置
- [ ] 微信SDK已在app启动时初始化
- [ ] share_service.dart文件已复制
- [ ] 基本分享功能测试通过
- [ ] 微信分享测试通过（如果需要）
- [ ] 系统分享测试通过
- [ ] 错误处理测试通过

## 🤝 技术支持

如果在移植过程中遇到问题：

1. 检查依赖版本是否匹配
2. 确认微信SDK配置是否正确
3. 查看控制台日志输出
4. 参考演示页面的实现

---

**分享服务版本**: 1.0.0  
**更新日期**: 2024年12月  
**兼容性**: Flutter 3.0+ 