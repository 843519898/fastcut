import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_module/services/common_service.dart';

/// 友盟推送回调监听器
abstract class UmengPushListener {
  /// 推送消息到达回调
  void onNotificationArrived(Map<String, dynamic> message);

  /// 推送消息点击回调
  void onNotificationClicked(Map<String, dynamic> message);

  /// 推送别名设置结果回调
  void onAliasSet(bool success, String? alias);

  /// 推送标签设置结果回调
  void onTagsSet(bool success, List<String>? tags);
}

/// 友盟SDK管理类
/// 专门用于推送通知、统计等功能
/// 使用MethodChannel进行原生通信，类似抖音SDK的模式
class UmengManager {
  static const MethodChannel _channel = MethodChannel('com.chanxuan.umeng');
  static UmengManager? _instance;

  // 推送监听器列表
  final List<UmengPushListener> _pushListeners = [];

  // Token上传状态
  bool _hasUploadedToken = false;
  String? _lastDeviceToken;

  // 隐私协议状态
  bool _privacyPolicyAccepted = false;
  bool _isInitialized = false;

  // 用户登录状态和信息
  bool _isUserLoggedIn = false;
  String? _currentUserId;
  Map<String, dynamic>? _currentUserInfo;

  // 友盟配置参数
  static const String _androidAppKey =
      '6852742279267e02108a70da'; // Android推送AppKey
  static const String _androidMessageSecret =
      '997e72c4540e6785f9fe235d673bc14c';
  static const String _iosAppKey = '68932b1a8fa09a5fd19ca617'; // iOS推送AppKey
  static const String _channel_name = 'default'; // 应用发布渠道

  // 友盟推送密钥（仅用于服务端API调用，客户端通常不需要）
  // static const String _androidMasterSecret = 'lw8hvjqxsgbsyxftnoc3wu5ahp4q0giq';
  // static const String _iosMasterSecret = 'v3fvioymqrwwfnpfmef1bcmyzaxcarg6';

  /// 单例获取实例
  static UmengManager get instance {
    _instance ??= UmengManager._internal();
    return _instance!;
  }

  UmengManager._internal() {
    // 监听原生回调
    _channel.setMethodCallHandler(_handleMethodCall);

    // 不再自动初始化，需要等待隐私协议同意后才初始化
    print('UmengManager: 已创建实例，等待隐私协议同意后初始化');
  }

  /// 处理原生方法调用
  Future<dynamic> _handleMethodCall(MethodCall call) async {
    print('UmengManager: 收到原生回调 - ${call.method}');

    switch (call.method) {
      case 'onPushRegistered':
        final deviceToken = call.arguments['deviceToken'] as String?;
        print('UmengManager: 推送注册成功，Token: $deviceToken');
        if (deviceToken != null && deviceToken.isNotEmpty) {
          _lastDeviceToken = deviceToken;

          // 检查用户登录状态，只有登录用户才上传Token
          if (_isUserLoggedIn && _currentUserId?.isNotEmpty == true) {
            print('UmengManager: 用户已登录(${_currentUserId})，开始上传Token');
            _uploadDeviceTokenForUser(deviceToken);
          } else {
            print('UmengManager: 用户未登录，缓存Token等待登录后上传');
          }
        }
        break;

      case 'onPushRegisterFailed':
        final errorCode = call.arguments['errorCode'] as String?;
        final errorDesc = call.arguments['errorDesc'] as String?;
        print('UmengManager: 推送注册失败 - 错误码: $errorCode, 描述: $errorDesc');
        break;

      case 'onNotificationArrived':
        final message = Map<String, dynamic>.from(call.arguments);
        print('UmengManager: 通知到达 - $message');
        for (var listener in _pushListeners) {
          listener.onNotificationArrived(message);
        }
        break;

      case 'onNotificationClicked':
        final message = Map<String, dynamic>.from(call.arguments);
        print('UmengManager: 通知被点击 - $message');
        for (var listener in _pushListeners) {
          listener.onNotificationClicked(message);
        }
        break;

      case 'onAliasSet':
        final success = call.arguments['success'] as bool;
        final alias = call.arguments['alias'] as String?;
        print('UmengManager: 别名设置结果 - 成功: $success, 别名: $alias');
        for (var listener in _pushListeners) {
          listener.onAliasSet(success, alias);
        }
        break;

      case 'onTagsSet':
        final success = call.arguments['success'] as bool;
        final tags = List<String>.from(call.arguments['tags'] ?? []);
        print('UmengManager: 标签设置结果 - 成功: $success, 标签: $tags');
        for (var listener in _pushListeners) {
          listener.onTagsSet(success, tags);
        }
        break;

      default:
        print('UmengManager: 未知的原生回调方法: ${call.method}');
        break;
    }
  }

  /// 设置隐私协议同意状态并初始化SDK
  /// [accepted] 是否同意隐私协议
  Future<void> setPrivacyPolicyAccepted(bool accepted) async {
    _privacyPolicyAccepted = accepted;

    if (accepted && !_isInitialized) {
      print('UmengManager: 隐私协议已同意，开始初始化SDK');
      await _autoInitialize();
      _isInitialized = true;
    } else if (!accepted) {
      print('UmengManager: 隐私协议未同意，不初始化SDK');
    }
  }

  /// 检查隐私协议状态
  bool get isPrivacyPolicyAccepted => _privacyPolicyAccepted;

  /// 检查SDK是否已初始化
  bool get isInitialized => _isInitialized;

  /// 设置用户登录状态和用户信息
  /// [userId] 用户ID
  /// [userInfo] 用户信息（可选）
  /// 登录成功后调用此方法，会自动上传已缓存的设备Token
  Future<void> setUserLoginStatus(String userId,
      {Map<String, dynamic>? userInfo}) async {
    print('UmengManager: 设置用户登录状态 - 用户ID: $userId');

    _isUserLoggedIn = true;
    _currentUserId = userId;
    _currentUserInfo = userInfo;

    // 设置友盟用户别名
    await setAlias(userId);

    // 如果有缓存的Token，立即上传
    if (_lastDeviceToken?.isNotEmpty == true) {
      print('UmengManager: 检测到缓存的Token，开始上传');
      await _uploadDeviceTokenForUser(_lastDeviceToken!);
    }
  }

  /// 清除用户登录状态
  void clearUserLoginStatus() {
    print('UmengManager: 清除用户登录状态');

    _isUserLoggedIn = false;
    _currentUserId = null;
    _currentUserInfo = null;
    _hasUploadedToken = false; // 重置上传状态

    // 清除友盟用户别名
    if (_currentUserId != null) {
      deleteAlias(_currentUserId!);
    }
  }

  /// 获取当前用户登录状态
  bool get isUserLoggedIn => _isUserLoggedIn;

  /// 获取当前用户ID
  String? get currentUserId => _currentUserId;

  /// 为已登录用户上传设备Token
  Future<void> _uploadDeviceTokenForUser(String deviceToken) async {
    if (!_isUserLoggedIn || _currentUserId?.isEmpty == true) {
      print('UmengManager: 用户未登录，无法上传Token');
      return;
    }

    if (_hasUploadedToken && _lastDeviceToken == deviceToken) {
      print('UmengManager: Token已上传过，跳过重复上传');
      return;
    }

    try {
      print('UmengManager: 开始为用户 $_currentUserId 上传设备Token...');

      // 构建包含用户信息的上传数据
      Map<String, dynamic> uploadData = {
        'device_token': deviceToken,
      };

      // 使用NetworkService进行Token上传
      final data = {
        'device_token': UmengManager.instance.getLastDeviceToken(),
      };
      deviceTokenUpdate(data);
    } catch (e) {
      print('UmengManager: 用户Token上传异常: $e');
      // 上传失败不影响其他功能，仅记录日志
    }
  }

  /// 手动重新上传当前用户的设备Token
  /// 通常在用户信息更新后调用
  Future<void> retryUploadTokenForCurrentUser() async {
    if (!_isUserLoggedIn) {
      print('UmengManager: 用户未登录，无法上传Token');
      return;
    }

    if (_lastDeviceToken?.isNotEmpty == true) {
      _hasUploadedToken = false; // 重置上传状态，允许重新上传
      await _uploadDeviceTokenForUser(_lastDeviceToken!);
    } else {
      // 如果没有缓存的Token，尝试重新获取
      String? token = await getDeviceToken();
      if (token != null) {
        await _uploadDeviceTokenForUser(token);
      } else {
        print('UmengManager: 无法获取设备Token');
      }
    }
  }

  /// 上传设备Token到服务端（旧方法，保持兼容性）
  @deprecated
  Future<void> _uploadDeviceToken(String deviceToken) async {
    print(
        'UmengManager: 调用了已废弃的_uploadDeviceToken方法，请使用_uploadDeviceTokenForUser');
    await _uploadDeviceTokenForUser(deviceToken);
  }

  /// 手动重新上传设备Token（如果需要的话）
  @deprecated
  Future<void> retryUploadDeviceToken() async {
    print(
        'UmengManager: 调用了已废弃的retryUploadDeviceToken方法，请使用retryUploadTokenForCurrentUser');
    await retryUploadTokenForCurrentUser();
  }

  /// 自动初始化友盟SDK（私有方法）
  Future<void> _autoInitialize() async {
    try {
      print('UmengManager: 开始自动初始化...');

      // 获取当前平台对应的AppKey
      String appKey = Platform.isAndroid ? _androidAppKey : _iosAppKey;
      String messageSecret = Platform.isAndroid ? _androidMessageSecret : '';

      final result = await _channel.invokeMethod('initSDK', {
        'appKey': appKey,
        'messageSecret': messageSecret,
      });

      if (result == 'success') {
        print('UmengManager: 友盟SDK初始化成功, AppKey: $appKey');
      } else {
        print('UmengManager: 友盟SDK初始化失败: $result');
      }
    } catch (e) {
      print('UmengManager: 自动初始化异常: $e');
    }
  }

  /// 手动初始化友盟SDK
  /// [appKey] 友盟应用的AppKey
  /// [channel] 应用发布渠道
  Future<bool> initSDK(String appKey, String channel) async {
    try {
      print('UmengManager: 手动初始化SDK...');

      final result = await _channel.invokeMethod('initSDK', {
        'appKey': appKey,
        'channel': channel,
      });

      if (result == 'success') {
        print('UmengManager: 手动初始化成功');
        return true;
      } else {
        print('UmengManager: 手动初始化失败: $result');
        return false;
      }
    } catch (e) {
      print('UmengManager: 手动初始化失败: $e');
      return false;
    }
  }

  /// 添加推送监听器
  /// [listener] 推送回调监听器
  void addPushListener(UmengPushListener listener) {
    if (!_pushListeners.contains(listener)) {
      _pushListeners.add(listener);
      print('UmengManager: 添加推送监听器');
    }
  }

  /// 移除推送监听器
  /// [listener] 推送回调监听器
  void removePushListener(UmengPushListener listener) {
    _pushListeners.remove(listener);
    print('UmengManager: 移除推送监听器');
  }

  /// 设置用户别名（用于精准推送）
  /// [alias] 用户别名，通常是用户ID
  Future<bool> setAlias(String alias) async {
    try {
      final result = await _channel.invokeMethod('setAlias', {
        'alias': alias,
      });

      print('UmengManager: 设置用户别名结果: $result');
      return result == 'success';
    } catch (e) {
      print('UmengManager: 设置用户别名失败: $e');
      return false;
    }
  }

  /// 删除用户别名
  Future<bool> deleteAlias(String alias) async {
    try {
      final result = await _channel.invokeMethod('deleteAlias', {
        'alias': alias,
      });

      print('UmengManager: 删除用户别名结果: $result');
      return result == 'success';
    } catch (e) {
      print('UmengManager: 删除用户别名失败: $e');
      return false;
    }
  }

  /// 设置用户标签（用于分类推送）
  /// [tags] 标签列表
  Future<bool> setTags(List<String> tags) async {
    try {
      final result = await _channel.invokeMethod('setTags', {
        'tags': tags,
      });

      print('UmengManager: 设置用户标签结果: $result');
      return result == 'success';
    } catch (e) {
      print('UmengManager: 设置用户标签失败: $e');
      return false;
    }
  }

  /// 获取设备推送Token
  String? getLastDeviceToken() {
    return _lastDeviceToken;
  }

  /// 获取设备推送Token
  Future<String?> getDeviceToken() async {
    try {
      final result = await _channel.invokeMethod('getDeviceToken');
      print('UmengManager: 获取设备Token: $result');
      return result;
    } catch (e) {
      print('UmengManager: 获取设备Token失败: $e');
      return null;
    }
  }

  /// 启用推送服务
  Future<bool> enablePush() async {
    try {
      final result = await _channel.invokeMethod('enablePush');
      print('UmengManager: 启用推送服务结果: $result');
      return result == 'success';
    } catch (e) {
      print('UmengManager: 启用推送服务失败: $e');
      return false;
    }
  }

  /// 禁用推送服务
  Future<bool> disablePush() async {
    try {
      final result = await _channel.invokeMethod('disablePush');
      print('UmengManager: 禁用推送服务结果: $result');
      return result == 'success';
    } catch (e) {
      print('UmengManager: 禁用推送服务失败: $e');
      return false;
    }
  }

  /// 统计自定义事件
  /// [eventId] 事件ID
  /// [attributes] 事件属性（可选）
  Future<void> trackEvent(String eventId,
      [Map<String, dynamic>? attributes]) async {
    try {
      await _channel.invokeMethod('trackEvent', {
        'eventId': eventId,
        'attributes': attributes ?? {},
      });
      print('UmengManager: 统计自定义事件: $eventId');
    } catch (e) {
      print('UmengManager: 统计自定义事件失败: $e');
    }
  }

  /// 统计页面开始
  /// [pageName] 页面名称
  Future<void> trackPageStart(String pageName) async {
    try {
      await _channel.invokeMethod('trackPageStart', {
        'pageName': pageName,
      });
      print('UmengManager: 页面开始统计: $pageName');
    } catch (e) {
      print('UmengManager: 页面开始统计失败: $e');
    }
  }

  /// 统计页面结束
  /// [pageName] 页面名称
  Future<void> trackPageEnd(String pageName) async {
    try {
      await _channel.invokeMethod('trackPageEnd', {
        'pageName': pageName,
      });
      print('UmengManager: 页面结束统计: $pageName');
    } catch (e) {
      print('UmengManager: 页面结束统计失败: $e');
    }
  }

  /// 获取SDK版本信息
  Future<Map<String, String>> getSDKInfo() async {
    try {
      final result = await _channel.invokeMethod('getSDKInfo');
      return Map<String, String>.from(result ?? {});
    } catch (e) {
      print('UmengManager: 获取SDK信息失败: $e');
      return {
        'common_sdk_version': '1.2.9',
        'push_sdk_version': '2.3.0',
        'android_app_key': _androidAppKey,
        'ios_app_key': _iosAppKey,
        'channel': _channel_name,
      };
    }
  }

  /// 获取当前渠道名
  Future<String> getChannelName() async {
    try {
      final result = await _channel.invokeMethod('getChannelName');
      final channelName = result?.toString() ?? 'default';
      print('UmengManager: 获取渠道名: $channelName');
      return channelName;
    } catch (e) {
      print('UmengManager: 获取渠道名失败: $e');
      return 'default';
    }
  }
}
