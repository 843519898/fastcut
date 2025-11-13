import 'package:flutter/material.dart';
import 'package:flutter_module/utils/umeng_manager.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../../../routes/route_name.dart';
import '../../../config/common_config.dart';
import '../../../models/login.m.dart'; // 导入UserInfo和LoginData模型
import 'aliyun_login_service.dart';
import '../loginApi/login_api.dart';
import '../../../utils/tool/token_manager.dart';
import '../../../provider/user_provider.dart'; // 导入UserProvider
import 'package:provider/provider.dart';
import '../../../services/common_service.dart'; // 导入getUserInfo接口

/// 登录状态枚举
enum LoginState {
  idle, // 空闲状态
  checking, // 检查一键登录可用性
  oneClickLogin, // 一键登录中
  normalLogin, // 普通登录中
  success, // 登录成功
  failed, // 登录失败
}

/// 登录类型枚举
enum LoginType {
  oneClick, // 一键登录
  smsCode, // 短信验证码登录
  password, // 密码登录
  wechat, // 微信登录
  apple, // Apple登录
}

/// 登录结果
class LoginResult {
  final bool success;
  final String? message;
  final LoginType? loginType;
  final String? token;
  final Map<String, dynamic>? userData;

  LoginResult({
    required this.success,
    this.message,
    this.loginType,
    this.token,
    this.userData,
  });

  LoginResult.success({this.loginType, this.token, this.userData})
      : success = true,
        message = null;

  LoginResult.failure(this.message)
      : success = false,
        loginType = null,
        token = null,
        userData = null;
}

/// 登录回调类型
typedef LoginCallback = void Function(LoginResult result);

/// 统一登录管理器
///
/// 使用全局NavigatorKey实现页面跳转，无需传递context
///
/// 使用示例：
/// ```dart
/// // 启动登录流程
/// await LoginManager.startLogin(
///   onComplete: (result) {
///     if (result.success) {
///       // 登录成功处理
///     } else {
///       // 登录失败处理
///     }
///   },
/// );
///
/// // 处理取消登录
/// LoginManager().handleCancellationWithoutContext(); // 不需要context
/// // 或者
/// LoginManager().handleCancellation(context); // 需要context
/// ```
class LoginManager {
  static final LoginManager _instance = LoginManager._internal();
  factory LoginManager() => _instance;
  LoginManager._internal();

  LoginState _currentState = LoginState.idle;
  LoginCallback? _onLoginComplete;

  /// 获取当前登录状态
  LoginState get currentState => _currentState;

  /// 安全的页面跳转方法
  void _safeNavigateTo(String routeName) {
    final navigatorState = commonConfig.getGlobalKey.currentState;
    if (navigatorState != null) {
      navigatorState.pushNamed(routeName);
    }
  }

  /// 安全的页面返回方法
  void _safeNavigateBack() {
    final navigatorState = commonConfig.getGlobalKey.currentState;
    if (navigatorState != null && navigatorState.canPop()) {
      navigatorState.pop();
    }
  }

  /// 统一登录入口 - 自动选择最佳登录方式
  static Future<void> startLogin({
    LoginCallback? onComplete,
    bool forceNormalLogin = false,
  }) async {
    _instance._onLoginComplete = onComplete;
    _instance._updateState(LoginState.checking);

    try {
      // 如果强制使用普通登录，直接显示普通登录页面
      if (forceNormalLogin) {
        _instance._showNormalLogin();
        return;
      }

      // 先执行预登录，再启动一键登录
      bool preLoginResult = await AliyunLoginService().preLogin();
      if (preLoginResult) {
        bool result = await AliyunLoginService().startAliLogin();
        if (!result) {
          print('一键登录启动失败，切换到普通登录');
          _instance._showNormalLogin();
        } else {
          _instance._updateState(LoginState.oneClickLogin);
        }
      } else {
        print('预登录失败，切换到普通登录');
        _instance._showNormalLogin();
      }
    } catch (e) {
      print('启动登录流程异常: $e');
      _instance._updateState(LoginState.failed);
      _instance._handleLoginResult(LoginResult.failure('启动登录失败: $e'));
    }
  }

  /// 显示普通登录页面
  void _showNormalLogin() {
    _updateState(LoginState.normalLogin);
    _safeNavigateTo(RouteName.normalLogin);
  }

  /// 切换到普通登录
  void _switchToNormalLogin() {
    try {
      _updateState(LoginState.normalLogin);

      // 关闭阿里云登录页面（如果存在）
      AliyunLoginService().hideLoginPage();

      // 显示普通登录页面
      _safeNavigateTo(RouteName.normalLogin);
    } catch (e) {
      _updateState(LoginState.normalLogin);
      _safeNavigateTo(RouteName.normalLogin);
    }
  }

  /// 处理切换登录方式（供外部调用）
  static void handleSwitchLogin() {
    _instance._switchToNormalLogin();
  }

  /// 处理取消登录（供外部调用）
  void handleCancellation(BuildContext context) {
    Navigator.pop(context);
  }

  /// 处理取消登录（不需要context）
  void handleCancellationWithoutContext() {
    _safeNavigateBack();
  }

  /// 交换token（用于普通登录验证码登录）
  Future<bool> exchangeToken(String casToken, LoginType loginType) async {
    try {
      // 使用正确的接口：传入castoken获取ckjToken
      final userInfo = await CASApi.exchangeToCommonToken(
        token: casToken,
        channel_id: "10066",
      );

      if (userInfo.isSuccess) {
        _updateState(LoginState.success);
        await _handleLoginSuccessWithUserInfo(userInfo, loginType);
        return true;
      } else {
        _updateState(LoginState.failed);
        _handleLoginResult(LoginResult.failure(userInfo.errorMessage));
        return false;
      }
    } catch (e) {
      _updateState(LoginState.failed);
      _handleLoginResult(LoginResult.failure('Token交换失败: $e'));
      return false;
    }
  }

  /// 处理登录成功，带用户信息
  Future<void> _handleLoginSuccessWithUserInfo(
      UserInfo userInfo, LoginType loginType) async {
    try {
      // 如果是一键登录，先关闭一键登录页面
      if (loginType == LoginType.oneClick) {
        try {
          AliyunLoginService().hideLoginPage();
        } catch (e) {
          print('关闭一键登录页面异常: $e');
        }
      }

      // 存储token到本地
      await TokenManager.saveToken(userInfo.userToken);

      // 存储完整的用户信息到本地
      await TokenManager.saveUserInfo(userInfo.toUserProviderJson());

      // 登录成功后上报设备id
      final data = {
        'device_token': UmengManager.instance.getLastDeviceToken(),
      };
      deviceTokenUpdate(data);

      // 更新UserProvider
      try {
        final context = commonConfig.getGlobalKey.currentContext;
        if (context != null) {
          // 获取完整的用户信息
          await _fetchAndUpdateUserInfo(context);
        }
      } catch (e) {
        print('更新UserProvider失败: $e');
      }

      // 处理登录结果，这会设置成功状态并通知回调
      _handleLoginResult(
        LoginResult.success(
          loginType: loginType,
          token: userInfo.userToken,
          userData: userInfo.toUserProviderJson(),
        ),
      );
    } catch (e) {
      print('处理登录成功异常: $e');
      _handleLoginResult(LoginResult.failure('登录后处理失败'));
    }
  }

  /// 获取授权类型字符串
  String _getGrantType(LoginType loginType) {
    switch (loginType) {
      case LoginType.oneClick:
        return 'alionekey';
      case LoginType.smsCode:
        return 'sms';
      case LoginType.password:
        return 'password';
      case LoginType.wechat:
      case LoginType.apple:
        return 'third_party';
    }
  }

  /// 更新登录状态
  void _updateState(LoginState newState) {
    _currentState = newState;
  }

  /// 处理登录结果
  void _handleLoginResult(LoginResult result) {
    // 先执行回调，避免状态变化影响回调逻辑
    _onLoginComplete?.call(result);

    if (result.success) {
      // 登录成功后，保持success状态一段时间，然后重置为idle
      _updateState(LoginState.success);

      // 延迟重置状态，给UI足够时间响应成功状态
      Future.delayed(Duration(milliseconds: 100), () {
        _reset();
      });
    } else {
      // 显示错误提示
      if (result.message != null) {
        Fluttertoast.showToast(
          msg: result.message!,
          toastLength: Toast.LENGTH_SHORT,
          gravity: ToastGravity.CENTER,
          backgroundColor: Colors.black87,
          textColor: Colors.white,
        );
      }

      // 登录失败，设置失败状态并立即重置为idle
      _updateState(LoginState.failed);

      // 延迟重置状态，给UI足够时间响应失败状态
      Future.delayed(Duration(milliseconds: 100), () {
        _reset();
      });
    }
  }

  /// 重置登录管理器状态
  void _reset() {
    _currentState = LoginState.idle;
    _onLoginComplete = null;
  }

  /// 处理用户取消登录
  void _handleCancellation() {
    try {
      // 尝试关闭阿里云登录页面（如果存在）
      AliyunLoginService().hideLoginPage();
    } catch (e) {
      print('关闭阿里云登录页面异常: $e');
    }

    // 直接处理取消结果，这会统一处理状态和回调
    _handleLoginResult(LoginResult.failure('取消登录'));
  }

  /// 获取并更新完整的用户信息到UserProvider
  Future<void> _fetchAndUpdateUserInfo(BuildContext context) async {
    try {
      // 调用common_service中的getUserInfo接口
      final response = await getUserInfo();

      if (response != null) {
        final userInfoMap = response as Map<String, dynamic>;
        // 如果API返回的是嵌套格式，需要提取data部分
        final userData =
            userInfoMap['data'] as Map<String, dynamic>? ?? userInfoMap;

        // 获取当前Provider中的基本信息（token等）
        final userProvider = Provider.of<UserProvider>(context, listen: false);
        final currentInfo = Map<String, dynamic>.from(userProvider.userInfo);

        // 合并基本信息和详细信息
        final completeUserInfo = {
          ...currentInfo,
          ...userData,
        };

        await userProvider.updateUserInfo(completeUserInfo);
      }
    } catch (e) {
      print('获取完整用户信息异常: $e');
    }
  }

  /// 处理阿里云一键登录回调（从应用启动时的回调调用）
  static Future<void> handleAliyunLoginCallback(
      String token, String? operator) async {
    try {
      // 调用阿里一键登录接口
      final userInfo = await CASApi.aliyunOneClickLogin(
        access_token: token,
        channel_id: "10066",
      );

      if (userInfo.isSuccess) {
        _instance._updateState(LoginState.success);
        await _instance._handleLoginSuccessWithUserInfo(
            userInfo, LoginType.oneClick);
      } else {
        _instance._updateState(LoginState.failed);

        // 如果有活跃的登录流程，通知失败
        if (_instance._onLoginComplete != null) {
          _instance
              ._handleLoginResult(LoginResult.failure(userInfo.errorMessage));
        }
      }
    } catch (e) {
      _instance._updateState(LoginState.failed);

      // 如果有活跃的登录流程，通知失败
      if (_instance._onLoginComplete != null) {
        _instance._handleLoginResult(LoginResult.failure('登录处理异常: $e'));
      }
    }
  }
}
