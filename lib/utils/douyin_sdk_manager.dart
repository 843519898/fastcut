import 'dart:io';
import 'package:flutter/services.dart';
import 'package:fluttertoast/fluttertoast.dart';

/// 抖音SDK回调监听器
abstract class DouyinCallbackListener {
  /// 授权回调 (暂不使用)
  void onLoginResult(String? result);

  /// 分享回调
  void onShareResult(String? result);
}

/// 抖音SDK管理类
/// 专门用于视频发布功能，不包含授权功能
/// 注意：需要手动集成抖音原生SDK，本类提供Flutter端接口封装
class DouyinSDKManager {
  static const MethodChannel _channel = MethodChannel('com.chanxuan.douyin');
  static DouyinSDKManager? _instance;

  // 回调监听器列表
  final List<DouyinCallbackListener> _listeners = [];

  /// 单例获取实例
  static DouyinSDKManager get instance {
    _instance ??= DouyinSDKManager._internal();
    return _instance!;
  }

  DouyinSDKManager._internal() {
    // 监听原生回调
    _channel.setMethodCallHandler(_handleMethodCall);

    // 自动初始化SDK
    _autoInitialize();
  }

  /// 自动初始化SDK（私有方法）
  Future<void> _autoInitialize() async {
    try {
      // 使用真实的抖音应用ClientKey和ClientSecret
      const clientKey = 'aw3e05t3m0d1kity';
      const clientSecret = '992976757c498d2ec3c201d1da2de82f';

      print('DouyinSDKManager: 开始自动初始化...');
      final result = await _channel.invokeMethod('initKey', {
        'clientKey': clientKey,
        'clientSecret': clientSecret,
      });

      if (result == 'success') {
        print('DouyinSDKManager: 自动初始化成功');
      } else {
        print('DouyinSDKManager: 自动初始化失败: $result');
      }
    } catch (e) {
      print('DouyinSDKManager: 自动初始化异常: $e');
    }
  }

  /// 初始化抖音SDK
  /// [clientKey] 抖音应用的ClientKey
  /// [clientSecret] 抖音应用的ClientSecret
  Future<bool> initSDK(String clientKey, String clientSecret) async {
    try {
      final result = await _channel.invokeMethod('initKey', {
        'clientKey': clientKey,
        'clientSecret': clientSecret,
      });
      return result == 'success';
    } catch (e) {
      print('抖音SDK初始化失败: $e');
      return false;
    }
  }

  /// 分享视频到抖音编辑页面
  /// [videoPathList] 视频文件路径列表 (Android传文件路径，iOS传相册localIdentifier)
  /// [imgPathList] 图片文件路径列表 (Android传文件路径，iOS传相册localIdentifier)
  /// [hashTagList] 话题标签列表
  /// [description] 视频描述
  /// [shareToPublish] 是否直接发布到抖音 (true直接发布，false仅到编辑页)
  /// [state] 自定义状态参数
  /// [appId] 应用ID
  /// [appTitle] 应用标题
  /// [appUrl] 应用URL
  Future<bool> shareVideoToDouyin({
    required List<String> videoPathList,
    List<String>? imgPathList,
    List<String>? hashTagList,
    String? description,
    bool shareToPublish = false,
    String? state,
    String? appId,
    String? appTitle,
    String? appUrl,
  }) async {
    try {
      // 验证参数
      if (videoPathList.isEmpty) {
        Fluttertoast.showToast(msg: '请选择要分享的视频');
        return false;
      }

      final result = await _channel.invokeMethod('shareToEditPage', {
        'videoPathList': videoPathList,
        'imgPathList': imgPathList ?? [],
        'hashTagList': hashTagList ?? [],
        'shareToPublish': shareToPublish,
        'state': state ?? '',
        'appId': appId ?? '',
        'appTitle': appTitle ?? '',
        'description': description ?? '',
        'appUrl': appUrl ?? '',
      });

      return result == 'success';
    } catch (e) {
      print('分享到抖音失败: $e');
      Fluttertoast.showToast(msg: '分享到抖音失败: $e');
      return false;
    }
  }

  /// 添加回调监听器
  void addCallbackListener(DouyinCallbackListener listener) {
    if (!_listeners.contains(listener)) {
      _listeners.add(listener);
    }
  }

  /// 移除回调监听器
  void removeCallbackListener(DouyinCallbackListener listener) {
    _listeners.remove(listener);
  }

  /// 清除所有监听器
  void clearListeners() {
    _listeners.clear();
  }

  /// 处理原生回调
  Future<void> _handleMethodCall(MethodCall call) async {
    switch (call.method) {
      case 'onShareResult':
        final result = call.arguments as String?;
        for (final listener in _listeners) {
          listener.onShareResult(result);
        }
        break;
      case 'onLoginResult':
        final result = call.arguments as String?;
        for (final listener in _listeners) {
          listener.onLoginResult(result);
        }
        break;
      default:
        break;
    }
  }

  /// 检查是否安装了抖音APP
  Future<bool> isDouyinInstalled() async {
    try {
      final result = await _channel.invokeMethod('isDouyinInstalled');
      return result == true;
    } catch (e) {
      print('检查抖音安装状态失败: $e');
      return false;
    }
  }

  /// 获取抖音版本信息
  Future<String?> getDouyinVersion() async {
    try {
      final result = await _channel.invokeMethod('getDouyinVersion');
      return result as String?;
    } catch (e) {
      print('获取抖音版本失败: $e');
      return null;
    }
  }
}

/// 抖音分享结果
class DouyinShareResult {
  final bool success;
  final String? errorCode;
  final String? errorMessage;
  final Map<String, dynamic>? data;

  DouyinShareResult({
    required this.success,
    this.errorCode,
    this.errorMessage,
    this.data,
  });

  factory DouyinShareResult.fromJson(Map<String, dynamic> json) {
    return DouyinShareResult(
      success: json['success'] ?? false,
      errorCode: json['errorCode']?.toString(),
      errorMessage: json['errorMessage']?.toString(),
      data: json['data'] as Map<String, dynamic>?,
    );
  }

  @override
  String toString() {
    return 'DouyinShareResult{success: $success, errorCode: $errorCode, errorMessage: $errorMessage, data: $data}';
  }
}
