import 'package:flutter/foundation.dart';
import '../utils/url_launcher_util.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum Environment { local, test, stage, release }

class AppEnv {
  static Environment _environment = Environment.test; // 默认为测试环境
  static const String _envKey = 'app_environment';
  static const String _proxyIpKey = 'proxy_ip';
  static const String _proxyPortKey = 'proxy_port';
  static const String _proxyEnabledKey = 'proxy_enabled';

  static const String appVer = '1.2.0';

  static String _proxyIp = '192.168.35.169';
  static String _proxyPort = '8110';
  static bool _proxyEnabled = false;

  // 初始化环境变量
  static Future<void> init({Environment? env}) async {
    if (isRelease) {
      _environment = Environment.release;
    } else {
      final prefs = await SharedPreferences.getInstance();
      // 如果传入了环境参数，保存它
      if (env != null) {
        _environment = env;
        await prefs.setString(_envKey, env.toString());
      } else {
        // 否则尝试从持久化存储中读取
        final savedEnv = prefs.getString(_envKey);
        if (savedEnv != null) {
          _environment = Environment.values.firstWhere(
                (e) => e.toString() == savedEnv,
            orElse: () => Environment.test,
          );
        } else {
          await prefs.setString(_envKey, Environment.test.toString());
          _environment = Environment.test;
        }
      }

      // 读取代理配置
      _proxyIp = prefs.getString(_proxyIpKey) ?? _proxyIp;
      _proxyPort = prefs.getString(_proxyPortKey) ?? _proxyPort;
      _proxyEnabled = prefs.getBool(_proxyEnabledKey) ?? _proxyEnabled;
    }
  }

  // 更新代理配置
  static Future<void> updateProxyConfig({
    String? proxyIp,
    String? proxyPort,
    bool? enabled,
  }) async {
    final prefs = await SharedPreferences.getInstance();

    if (proxyIp != null) {
      _proxyIp = proxyIp;
      await prefs.setString(_proxyIpKey, proxyIp);
    }

    if (proxyPort != null) {
      _proxyPort = proxyPort;
      await prefs.setString(_proxyPortKey, proxyPort);
    }

    if (enabled != null) {
      _proxyEnabled = enabled;
      await prefs.setBool(_proxyEnabledKey, enabled);
    }
  }

  // 获取代理配置
  static String get proxyIp => _proxyIp;
  static String get proxyPort => _proxyPort;
  static bool get proxyEnabled => _proxyEnabled;

  // 获取当前环境
  static Environment get environment => _environment;

  // 是否是测试环境
  static bool get isTest => kDebugMode;

  // 是否是生产环境
  static bool get isRelease => kReleaseMode;

  // 是否是本地环境
  static bool get isLocal => kDebugMode;

  // 是否是预发布环境
  static bool get isStage => kProfileMode;

  static String checkEnvironment() {
    if (kReleaseMode) {
      return 'release';
      // 配置生产环境 API 等
    } else if (kDebugMode) {
      return 'debug';
    } else if (kProfileMode) {
      return 'profile';
      // 配置预发布环境 API
    }
    return '默认环境';
  }

  // 根据环境获取API基础URL
  static String get apiBaseUrl {
    print('environment:$environment');
    if (isRelease) {
      return 'https://fastcut.chanxuan.com/api';
    }
    switch (environment) {
      case Environment.local:
        return 'https://fastcut-dev.chanxuan.com/api';
      case Environment.test:
        return 'https://fastcut-dev.chanxuan.com/api';
      case Environment.stage:
        return 'https://fastcut-stage.chanxuan.com/api';
      case Environment.release:
        return 'https://fastcut.chanxuan.com/api';
    }
  }

  // 根据环境获取API基础URL
  static String get captchaBaseUrl {
    print('environment:$environment');
    if (isRelease) {
      return 'https://captcha-service.chanmama.com/?aid=CMMPC';
    }
    switch (environment) {
      case Environment.local:
        return 'https://captcha-service.chanmama.com/?aid=UYSTTEST';
      case Environment.test:
        return 'https://captcha-service.chanmama.com/?aid=UYSTTEST';
      case Environment.stage:
        return 'https://captcha-service.chanmama.com/?aid=CMMPC';
      case Environment.release:
        return 'https://captcha-service.chanmama.com/?aid=CMMPC';
    }
  }

  // MARK: - 服务端请求域名
  static String get casCaptchaUrl {
    print('environment:$environment');
    if (isRelease) {
      return 'https://passport.chanmama.com';
    }
    switch (environment) {
      case Environment.local:
        return 'https://cmm-cas-test.cds8.cn';
      case Environment.test:
        return 'https://cmm-cas-test.cds8.cn';
      case Environment.stage:
        return 'https://cmm-cas-stage.cds8.cn';
      case Environment.release:
        return 'https://passport.chanmama.com';
    }
  }

  // MARK: - 服务端请求域名
  static String get casFastcutApiToolUrl {
    print('environment:$environment');
    if (isRelease) {
      return 'https://fastcut.chanxuan.com/api/tool';
    }
    switch (environment) {
      case Environment.local:
        return 'https://fastcut-dev.chanxuan.com/api/tool';
      case Environment.test:
        return 'https://fastcut-dev.chanxuan.com/api/tool';
      case Environment.stage:
        return 'https://fastcut-stage.chanxuan.com/api/tool';
      case Environment.release:
        return 'https://fastcut.chanxuan.com/api/tool';
    }
  }

  // 根据环境获取H5基础URL
  static String get h5BaseUrl {
    if (isRelease) {
      return 'https://h5app.chanxuan.com';
    }
    switch (environment) {
      case Environment.local:
        return 'https://cx-h5app-test.cds8.cn';
      case Environment.test:
        return 'https://cx-h5app-test.cds8.cn';
      case Environment.stage:
        return 'https://cx-h5app-stage.cds8.cn';
      case Environment.release:
        return 'https://h5app.chanxuan.com';
    }
  }

  // 构建商品详情页URL
  static String buildGoodsDetailUrl(String productId) {
    // UrlLauncherUtil.launchInAppBrowser('https://h5app.chanxuan.com/mini-selection/pages_kuaishou/hotCake/index?is_navi=0');
    // return 'https://cx-h5app-test.cds8.cn/mini-selection/pagesB/earnings/index?isKj=1';
    return '${h5BaseUrl}/h5/kj/goods-detail?product_id=$productId&env=flutter';
  }

  static String openKJH5Url(String router) {
    // UrlLauncherUtil.launchInAppBrowser('https://h5app.chanxuan.com/mini-selection/pages_kuaishou/hotCake/index?is_navi=0');
    // return 'https://cx-h5app-test.cds8.cn/mini-selection/pagesB/earnings/index?isKj=1';
    return '${h5BaseUrl}${router}';
  }

  // 根据环境获取用户服务API基础URL (与iOS配置保持一致)
  static String get userServiceApiBaseUrl {
    print('environment:$environment');
    if (isRelease) {
      return 'https://api-service.chanxuan.com';
    }
    switch (environment) {
      case Environment.local:
        return 'https://cmm-jx-test-api.cds8.cn';
      case Environment.test:
        return 'https://cmm-jx-test-api.cds8.cn';
      case Environment.stage:
        return 'https://cmm-jingxuan-stage-api.cds8.cn';
      case Environment.release:
        return 'https://api-service.chanxuan.com';
    }
  }
}
