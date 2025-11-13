# 友盟SDK快速启动指南 🚀

## ✅ 集成状态
- **Android**: 构建成功，原生SDK已集成 ✅
- **iOS**: 框架就绪，可直接使用 ✅  
- **Flutter**: 完整API已实现 ✅

## 🔑 配置信息
```dart
// Android推送
AppKey: 6852742279267e02108a70da
Message Secret: 997e72c4540e6785f9fe235d673bc14c

// iOS推送  
AppKey: 68932b1a8fa09a5fd19ca617
```

## 🚀 立即使用

### 1. 基础使用
```dart
import '../utils/umeng_manager.dart';

// 获取友盟管理器（自动初始化）
final umeng = UmengManager.instance;

// 获取设备推送Token
String? token = await umeng.getDeviceToken();

// 设置用户别名（精准推送）
await umeng.setAlias('user_12345');

// 设置用户标签（分类推送）
await umeng.setTags(['VIP用户', '活跃用户']);
```

### 2. 推送监听
```dart
class MyApp extends StatefulWidget implements UmengPushListener {
  @override
  void initState() {
    super.initState();
    UmengManager.instance.addPushListener(this);
  }
  
  @override
  void onNotificationClicked(Map<String, dynamic> message) {
    print('用户点击了推送: $message');
    // 处理推送点击逻辑
  }
  
  @override
  void onNotificationArrived(Map<String, dynamic> message) {
    print('收到推送消息: $message');
  }
  
  // 实现其他回调方法...
}
```

### 3. 事件统计
```dart
// 统计按钮点击
await umeng.trackEvent('button_click', {
  'page': 'home',
  'action': 'login'
});

// 页面统计
await umeng.trackPageStart('首页');
// ... 用户浏览页面
await umeng.trackPageEnd('首页');
```

## 📱 测试验证

### Android测试
```bash
cd android && ./gradlew assembleDebug
# ✅ BUILD SUCCESSFUL - 已验证通过
```

### 查看日志
运行应用后查看控制台输出：
```
UmengManager: 友盟SDK初始化成功, AppKey: 6852742279267e02108a70da
UmengManager: 设备Token: your_device_token_here
```

## 📋 核心功能清单

### ✅ 推送功能
- [x] 设备Token获取
- [x] 用户别名设置（精准推送）
- [x] 用户标签设置（分类推送）
- [x] 推送消息接收回调
- [x] 推送点击回调
- [x] 推送开启/关闭

### ✅ 统计功能  
- [x] 自定义事件统计
- [x] 页面访问统计
- [x] 实时数据上报

### ✅ 技术特性
- [x] 跨平台一致API
- [x] 异步回调支持
- [x] 错误处理机制
- [x] 自动初始化管理

## 🔧 高级配置

### 厂商推送通道（可选）
如需要厂商推送，在 `android/app/build.gradle` 中取消注释：
```gradle
// 取消注释启用小米推送
implementation 'com.umeng.umsdk:xiaomi-umengaccs:2.1.0'
implementation 'com.umeng.umsdk:xiaomi-push:5.9.9'
```

### 推送测试
1. 登录友盟推送后台
2. 创建测试推送消息
3. 使用获取到的设备Token进行测试

## 📖 完整文档
详细配置和API说明请查看：`友盟推送配置说明.md`

---
**🎯 Ready to Go!** 友盟SDK已完整集成，您可以立即开始使用所有功能！ 