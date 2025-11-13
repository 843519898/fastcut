import 'package:flutter/foundation.dart';

/// 第三方SDK配置
class ThirdPartyConfig {
  /// 友盟配置
  static const String umengAndroidAppKey = "6852742279267e02108a70da";
  static const String umengAndroidSecret = "c3d9572a480ad2f71547ed26958c4e42";
  static const String umengIOSAppKey = "685a767d79267e0210927d65";

  /// 微信配置（Android和iOS使用相同的AppId和AppSecret）
  static const String wechatAppId = "wx13a49ae41339b64e";
  static const String wechatAppSecret = "11f0bc4d87e5e05985466e67de20425d";
  static const String wechatUniversalLink = "https://h5app.chanxuan.com/kjapp/";

  /// 阿里云一键登录配置
  static const String aliyunAndroidSecretKey =
      "nTDxtYet4p59iFqeu2MIFP0cnb66NwmfinrT34bnRuvWaVGeYhj0OCkwHNaMOwRzw42wVURY7lx/L+sNszWD9P22pQZQ1pHpDhg8oUS1fU75umQ3U94wqe8gefF9CBZ1Y4Os7eBEH1Vah/rmvl158/F3BpCuaL4i66A0OqoOuvEmwrzqQawm4V7eXBJhr4VLrNIN+eydpaI9s8v3cT5IXvIeuy7GfLe+HetIKBj+ahcvG9Ch5mW6wI2Qg2O0W8M9LLWRXVkzU+DpXeZAyxSR1SsG35zlRA4MZZcOqlfRUFy1m61crsJi5Q==";
  static const String aliyunIOSSecretKey =
      "ciwRWVqGCywLBU+eFvn4If1U0N/RTrcCQwR4gY5wAQsmsx3RmJxFhKJjplVkaVNKe5AGifyXwCtZJXhM1g/WhRrnqfIDGlFfsAgVERqHrAICQ1iY1ystFzs/9qLG6p72i5qRBZWCGBuCG7wjrszVTqsW/Wxun3pntDj88BJ1tFMsoB4fO7oVbvlMyAx1o73Dh7ctoKPfJcP19oYx//S0fzQ0hQHvfZDzAc/7yF41NVZiAKsGrVMVgs2Lt2N8rQkGDgdEztQX5no=";

  /// 获取当前平台的友盟AppKey
  static String get currentUmengAppKey {
    return defaultTargetPlatform == TargetPlatform.android
        ? umengAndroidAppKey
        : umengIOSAppKey;
  }

  /// 获取微信AppId（Android和iOS通用）
  static String get currentWechatAppId => wechatAppId;

  /// 获取微信AppSecret（Android和iOS通用）
  static String get currentWechatAppSecret => wechatAppSecret;

  /// 获取当前平台的阿里云SecretKey
  static String get currentAliyunSecretKey {
    return defaultTargetPlatform == TargetPlatform.android
        ? aliyunAndroidSecretKey
        : aliyunIOSSecretKey;
  }

  /// 配置验证
  static bool get isConfigured {
    return currentUmengAppKey.isNotEmpty &&
        currentWechatAppId.isNotEmpty &&
        currentWechatAppSecret.isNotEmpty &&
        currentAliyunSecretKey.isNotEmpty;
  }
}
