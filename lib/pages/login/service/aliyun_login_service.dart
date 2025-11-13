import 'dart:ui' as ui;
import 'package:fluttertoast/fluttertoast.dart';
import 'package:flutter/material.dart';
import '../../../config/third_party_config.dart';
import 'package:flutter/services.dart';

// 回调函数类型定义
typedef LoginSuccessCallback = Function(String token, String? operator);
typedef SwitchLoginCallback = Function();
typedef CancelCallback = Function();

/// 阿里云一键登录服务
class AliyunLoginService {
  static final AliyunLoginService _instance = AliyunLoginService._internal();
  factory AliyunLoginService() => _instance;
  AliyunLoginService._internal();

  // 用于存储回调函数
  LoginSuccessCallback? _onLoginSuccess;
  SwitchLoginCallback? _onSwitchLogin;
  CancelCallback? _onCancel;

  // SDK是否已初始化
  bool _isHasInitialized = false;
  bool _isInitialized = false;

  // MethodChannel用于与原生通信
  static const MethodChannel _channel = MethodChannel('ali_auth_channel');

  /// 获取SDK初始化状态
  bool get isSDKInitialized => _isInitialized;

  // 设置登录成功回调
  void setOnLoginSuccessListener(LoginSuccessCallback callback) {
    _onLoginSuccess = callback;
  }

  // 设置切换登录方式回调
  void setOnSwitchLoginListener(SwitchLoginCallback callback) {
    _onSwitchLogin = callback;
  }

  // 设置取消登录回调
  void setOnCancelListener(CancelCallback callback) {
    _onCancel = callback;
  }

  /// 获取屏幕高度（逻辑像素）
  double getScreenHeight() {
    final view = ui.PlatformDispatcher.instance.views.first;
    return view.physicalSize.height / view.devicePixelRatio;
  }

  /// 获取屏幕宽度（逻辑像素）
  double getScreenWidth() {
    final view = ui.PlatformDispatcher.instance.views.first;
    return view.physicalSize.width / view.devicePixelRatio;
  }

  /// 获取设备像素比
  double getDevicePixelRatio() {
    final view = ui.PlatformDispatcher.instance.views.first;
    return view.devicePixelRatio;
  }

  /// 获取状态栏高度（逻辑像素）
  double getStatusBarHeight() {
    final view = ui.PlatformDispatcher.instance.views.first;
    return view.padding.top / view.devicePixelRatio;
  }

  /// 获取底部安全区域高度（逻辑像素）
  double getBottomSafeHeight() {
    final view = ui.PlatformDispatcher.instance.views.first;
    return view.padding.bottom / view.devicePixelRatio;
  }

  double getTopSafeHeight() {
    final view = ui.PlatformDispatcher.instance.views.first;
    return view.padding.top / view.devicePixelRatio;
  }

  /// 初始化阿里云一键登录SDK
  Future<bool> initAliAuth() async {
    if (_isInitialized) {
      return true;
    }

    try {
      // 获取当前平台的SecretKey
      String androidSecretKey = ThirdPartyConfig.aliyunAndroidSecretKey;
      String iosSecretKey = ThirdPartyConfig.aliyunIOSSecretKey;

      if (androidSecretKey.isEmpty || iosSecretKey.isEmpty) {
        return false;
      }

      // 使用MethodChannel调用原生SDK
      try {
        print('开始初始化阿里云一键登录SDK...');
        final result = await _channel.invokeMethod('initSdk', {
          'androidKey': androidSecretKey,
          'iosKey': iosSecretKey,
          'isDebug': true, // 开启调试模式以便排查问题
        });

        print('SDK初始化返回结果: $result');

        if (result != null && result is Map) {
          String? resultCode = result['resultCode']?.toString();
          if (resultCode == '600000' || resultCode == '600001') {
            _isInitialized = true;
            _isHasInitialized = true;
            print('阿里云一键登录SDK初始化成功');
            return true;
          } else {
            String errorMsg = result['msg']?.toString() ?? '未知错误';
            print('SDK初始化失败: resultCode=$resultCode, msg=$errorMsg');
            _handleInitializationError(resultCode, errorMsg);
            return false;
          }
        } else {
          print('SDK初始化返回数据异常: $result');
          _showErrorToast('一键登录初始化失败');
          return false;
        }
      } catch (e) {
        print('阿里云一键登录SDK初始化异常: $e');
        _showErrorToast('一键登录初始化失败: $e');
        return false;
      }

      _isInitialized = true;
      _isHasInitialized = true;
      return true;
    } catch (e) {
      print('SDK初始化异常: $e');
      _showErrorToast('SDK初始化失败，请检查网络连接');
      _isInitialized = false;
      return false;
    }
  }

  /// 处理初始化错误
  void _handleInitializationError(String? resultCode, String errorMsg) {
    switch (resultCode) {
      case '600002':
        _showErrorToast('应用配置错误，请联系客服');
        break;
      case '600003':
        _showErrorToast('SDK版本不兼容');
        break;
      default:
        _showErrorToast('初始化失败: $errorMsg');
        break;
    }
  }

  /// 监听SDK回调的结果
  void _onEvent(dynamic event) {
    if (event == null) return;
    String? resultCode = event['code']?.toString();
    String? msg = event['msg']?.toString();
    String? token = event['data']?.toString();

    switch (resultCode) {
      case '600000': // 获取Token成功
        if (token != null && token.isNotEmpty) {
          if (_onLoginSuccess != null) {
            try {
              _onLoginSuccess!(token, "aliyun");
            } catch (e) {
              print('实例回调异常: $e');
            }
          } else {
            print('所有回调都为空！');
          }
        } else {
          _showErrorToast('登录失败，请重试');
        }
        break;

      case '600001': // 唤起授权页成功
        break;

      case '600002': // 授权页已存在，等待用户操作（正常状态）
        print('授权页已存在，等待用户操作...');
        // 这是正常的中间状态，不需要报错或切换登录方式
        break;

      case '600004': // 获取Token失败
        _showErrorToast('登录失败，请重试');
        _onSwitchLogin?.call();
        break;

      case '600005': // 预取号失败
        _showErrorToast('网络异常，请检查网络连接');
        _onSwitchLogin?.call();
        break;

      case '600006': // 网络异常
        _showErrorToast('网络连接异常，请检查网络设置');
        _onSwitchLogin?.call();
        break;

      case '600007': // 未检测到SIM卡
        _showErrorToast('未检测到SIM卡，请使用其他登录方式');
        _onSwitchLogin?.call();
        break;

      case '600008': // 蜂窝网络不可用
        _showErrorToast('请检查手机网络设置');
        _onSwitchLogin?.call();
        break;

      case '600009': // 应用签名错误
        _showErrorToast('应用配置错误，请联系客服');
        _onSwitchLogin?.call();
        break;

      case '600010': // 未知运营商
        _showErrorToast('不支持当前运营商，请使用其他登录方式');
        _onSwitchLogin?.call();
        break;

      case '600011': // 运营商维护升级
        _showErrorToast('运营商系统维护中，请稍后重试');
        _onSwitchLogin?.call();
        break;

      case '600012': // 终端不支持认证
        _showErrorToast('当前设备不支持一键登录');
        _onSwitchLogin?.call();
        break;

      case '600013': // 短信上行失败
        _showErrorToast('网络异常，请重试');
        _onSwitchLogin?.call();
        break;

      case '600014': // 手机号码格式错误
        _showErrorToast('手机号码异常，请使用其他登录方式');
        _onSwitchLogin?.call();
        break;

      case '600015': // 短信验证码校验失败
        _showErrorToast('验证失败，请重试');
        _onSwitchLogin?.call();
        break;

      case '600024': // 需要调用login方法
        _performLogin();
        break;

      case '700000': // 点击返回按钮，⽤户取消免密登录
        _onCancel?.call();
        break;

      case '700001': // 点击切换按钮，⽤户取消免密登录
        _onSwitchLogin?.call();
        break;

      case '700002': // 点击登录按钮事件
        break;

      case '700003': // 点击check box事件
        break;

      case '700004': // 用户点击协议
        break;

      case '500004': // 初始化完成
        break;

      case '600026': // 授权⻚已加载时不允许调⽤加速或预取号接⼝
        break;

      default:
        _onSwitchLogin?.call();
        break;
    }
  }

  /// 监听SDK错误回调
  void _onError(dynamic error) {
    _showErrorToast('登录异常，请重试');
    _onSwitchLogin?.call();
  }

  /// 启动阿里云一键登录
  Future<bool> startAliLogin() async {
    try {
      // 确保SDK已初始化（通常在preLogin中已检查）
      if (!_isInitialized) {
        print('StartAliLogin: SDK未初始化');
        return false;
      }

      // 直接执行登录，环境检查应该在preLogin中已完成
      await _performLogin();
      return true;
    } catch (e) {
      print('StartAliLogin: 启动一键登录异常: $e');
      return false;
    }
  }

  /// 执行登录
  Future<void> _performLogin() async {
    try {
      // 获取屏幕尺寸和安全区域
      final view = ui.PlatformDispatcher.instance.views.first;
      final screenSize = view.physicalSize / view.devicePixelRatio;
      final topSafeHeight = view.padding.top / view.devicePixelRatio;
      final loginBtnOffsetY = screenSize.height * 0.55; // 登录按钮位置

      // 配置UI样式
      final config = {
        'timeout': 5000,
        // 基础配置
        'isDebug': false,
        'pageType': 'fullPort', // 全屏模式

        // 导航栏配置
        'lightColor': true,
        'navHidden': false,
        'navText': '',
        'navColor': '#00000000',
        'navReturnHidden': false,
        'navReturnImgPath': 'asset/onekeylogin/ali_login_back.png',
        'navReturnScaleType': 'fitCenter',

        // 背景配置
        'backgroundColor': '#FFFFFF',
        'pageBackgroundPath': 'asset/onekeylogin/ali_login_bg.png',
        'backgroundImageContentMode': 'top',

        // Logo配置
        'logoImgPath': 'asset/onekeylogin/ali_login_logo.png',
        'sloganText': '带货短视频一键快剪',
        'logoHidden': false,
        'logoWidth': 120,
        'logoHeight': 135,
        'logoOffsetY': topSafeHeight + 102,
        'logoScaleType': 'fitCenter',

        // 登录按钮配置
        'logBtnText': '本机号码一键登录',
        'logBtnTextColor': '#FFFFFF',
        'logBtnTextSize': 18,
        'logBtnHeight': 49,
        'logBtnMarginLeftAndRight': 0,
        'logBtnOffsetY': loginBtnOffsetY,
        'logBtnBackgroundPath':
            'asset/onekeylogin/login_btn_normal.png,asset/onekeylogin/login_btn_unable.png,asset/onekeylogin/login_btn_normal.png',

        // 手机号显示配置
        'numberColor': '#2E2E33',
        'numberSize': 24,
        'numFieldOffsetY': loginBtnOffsetY - 58,

        // 切换登录方式配置
        'switchAccText': '其他方式登录',
        'switchCheck': false,
        'switchAccTextColor': '#2E2E33',
        'switchAccTextSize': 14,
        'switchOffsetY': loginBtnOffsetY + 49 + 16,

        // 隐私协议配置
        'protocolOneName': '《用户协议》',
        'protocolOneURL': 'https://h5app.chanxuan.com/h5/kj/user',
        'protocolTwoName': '《隐私政策》',
        'protocolTwoURL': 'https://h5app.chanxuan.com/h5/kj/privacy',
        'privacyBefore': '我已阅读并同意',
        'protocolOwnColor': '#2E2E33',
        'protocolOwnTwoColor': '#2E2E33',
        'protocolOwnThreeColor': '#2E2E33',
        'protocolOwnOneColor': '#2E2E33',
        'protocolColor': '#BABBBC',
        'protocolGravity': 'centerHorizontal',
        'privacyTextSize': 12,
        'privacyOffsetX': 58,
        'privacyOffsetY': loginBtnOffsetY + 49 + 16 + 48 + 24,

        // 复选框配置
        'uncheckedImgPath': 'asset/onekeylogin/check_off.png',
        'checkedImgPath': 'asset/onekeylogin/check_on.png',

        // WebView导航栏配置
        'webNavColor': '#FFFFFF',
        'webNavTextColor': '#1D2129',
        'webNavTextSize': 17,
        'webNavReturnImgPath': 'asset/onekeylogin/ali_login_back_web.png',
      };

      try {
        final result = await _channel.invokeMethod('login', config);

        if (result != null && result is Map) {
          String? resultCode = result['resultCode']?.toString();
          // 登录成功的状态码：
          // 600000: 标准的登录成功
          // 600001: 在某些SDK版本或场景中也表示登录成功
          if (resultCode == '600000' || resultCode == '600001') {
            // 登录成功，提取token - 使用安全的类型转换
            Map<String, dynamic>? data = _safeMapConversion(result['data']);
            String? token = data?['token']?.toString();

            if (token != null && token.isNotEmpty) {
              _onLoginSuccess?.call(token, "aliyun");
              return;
            }
          }

          // 登录失败或取消，切换到其他登录方式
          String msg = result['msg']?.toString() ?? '登录失败';
          print('一键登录失败: $msg');
          _onSwitchLogin?.call();
        }
      } catch (e) {
        print('一键登录异常: $e');
        _onSwitchLogin?.call();
      }
    } catch (e) {
      print('登录异常: $e');
      _showErrorToast('登录失败，请重试');
      _onSwitchLogin?.call();
    }
  }

  /// 隐藏一键登录页面
  Future<void> hideLoginPage() async {
    try {
      try {
        await _channel.invokeMethod('quitPage');
      } catch (e) {
        print('退出登录页面异常: $e');
      }
    } catch (e) {}
  }

  /// 检查环境是否支持一键登录
  Future<bool> checkEnvAvailable() async {
    try {
      try {
        final result = await _channel.invokeMethod('checkCellularDataEnable');
        if (result != null && result is Map) {
          return result["data"] == true;
        }
        return false;
      } catch (e) {
        print('检查蜂窝网络异常: $e');
        return false;
      }
    } catch (e) {
      return false;
    }
  }

  /// 预登录 - 检查环境和网络条件（优化版本）
  Future<bool> preLogin() async {
    try {
      print('PreLogin: 开始预登录检查...');

      // 检查SDK是否已初始化
      if (!_isInitialized) {
        print('PreLogin: SDK未初始化，开始初始化...');
        bool initResult = await initAliAuth();
        if (!initResult) {
          print('PreLogin: SDK初始化失败');
          return false;
        }

        // 优化：初始化过程已经包含了环境检查，直接使用初始化结果
        print('PreLogin: SDK初始化成功，已完成环境检查');
        return true;
      }

      // SDK已初始化，进行环境检查
      print('PreLogin: SDK已初始化，检查蜂窝网络可用性...');
      try {
        final result = await _channel.invokeMethod('checkCellularDataEnable');
        print('PreLogin: 蜂窝网络检查结果: $result');

        if (result != null && result is Map) {
          String? resultCode = result['resultCode']?.toString();
          String? msg = result['msg']?.toString();
          // 在环境检查中，主要以600000为成功标准，600001作为观察记录
          bool isAvailable = resultCode == '600000';

          if (isAvailable) {
            print('PreLogin: 蜂窝网络检查通过，支持一键登录');
            return true;
          } else {
            print('PreLogin: 蜂窝网络不可用，resultCode: $resultCode, msg: $msg');
            // 根据错误码提供更详细的错误信息
            switch (resultCode) {
              case '600001':
                print('PreLogin: 检测错误码600001 - 如果应该支持一键登录，请反馈给开发者');
                break;
              case '600007':
                print('PreLogin: 检测错误 - 蜂窝网络不可用或未检测到SIM卡');
                break;
              case '600008':
                print('PreLogin: 检测错误 - SDK状态异常，尝试重新初始化');
                // SDK状态异常，重置状态并尝试重新初始化
                _isInitialized = false;
                return await preLogin();
              case '600009':
                print('PreLogin: 检测错误 - 应用签名或配置问题');
                break;
              default:
                print('PreLogin: 未知错误码: $resultCode');
            }
            return false;
          }
        } else {
          print('PreLogin: 蜂窝网络检查返回空结果');
          return false;
        }
      } catch (e) {
        print('PreLogin: 蜂窝网络检查异常: $e');
        return false;
      }
    } catch (e) {
      print('PreLogin: 预登录检查异常: $e');
      return false;
    }
  }

  /// 获取运营商信息
  Future<String?> getOperatorInfo() async {
    try {
      // 本地插件暂时不支持获取运营商信息，返回默认值
      return "Unknown";
    } catch (e) {
      return null;
    }
  }

  /// 清理资源
  void dispose() {
    _onLoginSuccess = null;
    _onSwitchLogin = null;
    _onCancel = null;
    try {
      // dispose通过MainActivity的onDestroy自动处理
    } catch (e) {}
  }

  /// 显示错误提示
  void _showErrorToast(String message) {
    Fluttertoast.showToast(
      msg: message,
      toastLength: Toast.LENGTH_SHORT,
      gravity: ToastGravity.CENTER,
      backgroundColor: Colors.black87,
      textColor: Colors.white,
    );
  }

  /// 安全地将动态Map转换为Map<String, dynamic>
  /// 用于处理原生端返回的Map<Object?, Object?>类型
  Map<String, dynamic>? _safeMapConversion(dynamic value) {
    if (value == null) return null;
    if (value is Map<String, dynamic>) return value;
    if (value is Map) {
      try {
        return Map<String, dynamic>.from(value);
      } catch (e) {
        print('AliAuth: Map类型转换异常: $e');
        return null;
      }
    }
    return null;
  }

  /// 获取当前运营商名称
  Future<String> getCurrentCarrierName() async {
    try {
      // 本地插件暂时不支持获取运营商信息
      return '本地网络';
    } catch (e) {
      return '未知运营商';
    }
  }

  /// 获取SDK版本号
  Future<String> getSdkVersion() async {
    try {
      // 返回本地插件版本
      return '1.3.0-local';
    } catch (e) {
      return '未知版本';
    }
  }

  /// 暂停监听
  void pause() {
    try {
      // 本地插件暂时不需要暂停监听
    } catch (e) {}
  }

  /// 恢复监听
  void resume() {
    try {
      // 本地插件暂时不需要恢复监听
    } catch (e) {}
  }

  /// 测试阿里云一键登录功能 - 用于验证修复效果
  Future<Map<String, dynamic>> testAliLoginFunction() async {
    Map<String, dynamic> testResult = {
      'sdkInitialized': false,
      'networkAvailable': false,
      'canStartLogin': false,
      'errors': <String>[],
      'details': <String, dynamic>{},
    };

    try {
      print('=== 开始测试阿里云一键登录功能 ===');

      // 1. 测试SDK初始化
      print('1. 测试SDK初始化...');
      bool initResult = await initAliAuth();
      testResult['sdkInitialized'] = initResult;
      testResult['details']['initResult'] = initResult;

      if (!initResult) {
        testResult['errors'].add('SDK初始化失败');
        print('SDK初始化失败，终止测试');
        return testResult;
      }
      print('✅ SDK初始化成功');

      // 2. 测试网络环境检查
      print('2. 测试网络环境检查...');
      bool networkResult = await preLogin();
      testResult['networkAvailable'] = networkResult;
      testResult['details']['networkResult'] = networkResult;

      if (!networkResult) {
        testResult['errors'].add('网络环境不支持一键登录');
        print('❌ 网络环境检查失败');
      } else {
        print('✅ 网络环境检查通过');
      }

      // 3. 测试是否可以启动登录（不实际登录）
      print('3. 测试登录启动能力...');
      if (_isInitialized && networkResult) {
        testResult['canStartLogin'] = true;
        print('✅ 具备启动一键登录的条件');
      } else {
        testResult['canStartLogin'] = false;
        testResult['errors'].add('不具备启动一键登录的条件');
        print('❌ 不具备启动一键登录的条件');
      }

      // 4. 获取运营商信息
      print('4. 获取运营商信息...');
      try {
        String? operatorInfo = await getOperatorInfo();
        testResult['details']['operator'] = operatorInfo;
        print('运营商信息: $operatorInfo');
      } catch (e) {
        print('获取运营商信息失败: $e');
      }

      // 5. 测试环境可用性检查
      print('5. 测试环境可用性...');
      try {
        bool envAvailable = await checkEnvAvailable();
        testResult['details']['envAvailable'] = envAvailable;
        print('环境可用性: $envAvailable');
      } catch (e) {
        print('环境可用性检查异常: $e');
        testResult['details']['envAvailable'] = false;
      }

      print('=== 测试完成 ===');

      if (testResult['canStartLogin']) {
        print('🎉 阿里云一键登录功能正常，可以使用');
      } else {
        print('⚠️  阿里云一键登录功能存在问题，建议使用普通登录');
      }
    } catch (e) {
      print('测试过程中发生异常: $e');
      testResult['errors'].add('测试异常: $e');
    }

    return testResult;
  }
}
