import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:fluwx/fluwx.dart';
import '../pages/login/service/wechat_login_service.dart';
import '../pages/login/service/aliyun_login_service.dart';
import '../config/third_party_config.dart';
import 'umeng_manager.dart';
import 'douyin_sdk_manager.dart';

/// 第三方SDK初始化管理器
class ThirdPartyInit {
  static bool _isInitialized = false;

  /// 初始化所有第三方SDK
  static Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      print('开始初始化第三方SDK...');

      // 检查配置
      if (!ThirdPartyConfig.isConfigured) {
        print('第三方SDK配置不完整，跳过初始化');
        return;
      }

      // 初始化不需要隐私权限的SDK
      await _initBasicSDKs();

      // 注意：友盟SDK不在此处初始化，改为在用户同意隐私协议后调用
      // 注意：阿里云一键登录SDK在appSetupInit()中单独设置回调
      // 实际初始化将在用户首次需要登录时进行

      _isInitialized = true;
      print('第三方SDK初始化完成');
    } catch (e) {
      print('第三方SDK初始化失败: $e');
    }
  }

  /// 初始化不需要隐私权限的基础SDK
  static Future<void> _initBasicSDKs() async {
    // 初始化微信SDK (不涉及数据收集)
    await _initWechatSDK();

    // 初始化抖音SDK (分享功能，不涉及数据收集)
    await _initDouyinSDK();
  }

  /// 初始化需要隐私权限的SDK (在用户同意隐私协议后调用)
  static Future<void> _initPrivacyRelatedSDKs() async {
    // 初始化友盟SDK (涉及数据收集和推送)
    await _initUmengSDK();

    // 如果有其他涉及隐私的SDK，也在这里初始化
  }

  /// 公共方法：初始化隐私相关的SDK (供外部调用)
  static Future<void> initPrivacyRelatedSDKs() async {
    await _initPrivacyRelatedSDKs();
  }

  /// 初始化微信SDK
  static Future<void> _initWechatSDK() async {
    try {
      print('正在初始化微信SDK...');
      print('微信AppId: ${ThirdPartyConfig.currentWechatAppId}');
      print('微信UniversalLink: ${ThirdPartyConfig.wechatUniversalLink}');

      final wechatService = WechatLoginService();
      await wechatService.initWechatSdk();
      print('微信SDK初始化成功');
    } catch (e) {
      print('微信SDK初始化异常: $e');
    }
  }

  /// 初始化友盟SDK
  static Future<void> _initUmengSDK() async {
    try {
      print('正在初始化友盟SDK...');

      // 直接初始化友盟SDK
      await UmengManager.instance.setPrivacyPolicyAccepted(true);

      print('友盟SDK初始化成功');
    } catch (e) {
      print('友盟SDK初始化异常: $e');
    }
  }

  /// 初始化抖音SDK
  static Future<void> _initDouyinSDK() async {
    try {
      print('正在初始化抖音SDK...');

      // 获取抖音管理器实例（会自动初始化）
      DouyinSDKManager.instance;

      print('抖音SDK初始化成功');
    } catch (e) {
      print('抖音SDK初始化异常: $e');
    }
  }

  /// 获取初始化状态
  static bool get isInitialized => _isInitialized;

  /// 重新初始化（用于配置更新后）
  static Future<void> reinitialize() async {
    _isInitialized = false;
    await initialize();
  }

  /// 检查特定SDK是否可用
  static Future<bool> isAliyunSDKAvailable() async {
    try {
      return AliyunLoginService().isSDKInitialized;
    } catch (e) {
      print('检查阿里云SDK状态异常: $e');
      return false;
    }
  }

  /// 检查微信SDK是否可用
  static Future<bool> isWechatSDKAvailable() async {
    try {
      // 直接使用fluwx检查微信是否安装
      final fluwx = Fluwx();
      return await fluwx.isWeChatInstalled;
    } catch (e) {
      print('检查微信SDK状态异常: $e');
      return false;
    }
  }

  /// 获取可用的登录方式
  static Future<List<String>> getAvailableLoginMethods() async {
    final methods = <String>[];

    // 检查阿里云一键登录
    if (await isAliyunSDKAvailable()) {
      methods.add('aliyun');
    }

    // 检查微信登录
    if (await isWechatSDKAvailable()) {
      methods.add('wechat');
    }

    // Apple登录仅在iOS平台可用
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      methods.add('apple');
    }

    // 始终支持普通登录
    methods.add('normal');

    return methods;
  }
}
