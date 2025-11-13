import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import '../../pages/login/service/login_manager.dart';
import 'dart:async';
import '../../models/login.m.dart';

class TokenManager {
  static const String _tokenKey = 'user_token';
  static const String _userInfoKey = 'user_info';
  static const String _biTokenKey = 'bi_token';

  // 用于等待登录结果的 Completer
  static Completer<bool>? _loginCompleter;

  static Future<void> saveToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);
  }

  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_tokenKey);
  }

  // 保存用户信息（Map）
  static Future<void> saveUserInfo(Map<String, dynamic> userInfo) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _userInfoKey,
      userInfo == null ? '' : _encodeMap(userInfo),
    );
  }

  // 获取用户信息（Map）
  static Future<Map<String, dynamic>?> getUserInfo() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = prefs.getString(_userInfoKey);
    if (jsonStr == null || jsonStr.isEmpty) return null;
    return _decodeMap(jsonStr);
  }

  // 获取UserInfo对象
  static Future<UserInfo?> getUserInfoModel() async {
    try {
      final userInfoMap = await getUserInfo();
      if (userInfoMap == null) return null;

      // 导入UserInfo模型
      // import '../../models/login.m.dart';
      return UserInfo.fromJson(userInfoMap);
    } catch (e) {
      print('获取UserInfo对象失败: $e');
      return null;
    }
  }

  // 保存BI Token
  static Future<void> saveBiToken(String biToken) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_biTokenKey, biToken);
  }

  // 获取BI Token
  static Future<String?> getBiToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_biTokenKey);
  }

  // 只判断是否登录,不跳转登录
  static Future<bool> isLogin() async {
    try {
      final token = await TokenManager.getToken();
      if (token == null || token.isEmpty) {
        return false;
      }
      return true;
    } catch (e) {
      return false;
    }
  }

  // 检查登录状态并执行回调（支持异步回调）
  static Future<void> checkLoginAndExecute({
    required Future<void> Function() onLoginSuccess,
    Future<void> Function()? onLoginFailed,
  }) async {
    try {
      // 检查用户是否已登录
      final token = await TokenManager.getToken();
      print(
        'TokenManager.checkLoginAndExecute() - 获取到的token: ${token?.substring(0, token.length > 20 ? 20 : token.length)}...',
      );

      if (token == null || token.isEmpty) {
        // 用户未登录，跳转到登录页面
        print('用户未登录，跳转到登录页面');
        LoginManager.startLogin(forceNormalLogin: false);
        // 执行登录失败的回调
        if (onLoginFailed != null) {
          await onLoginFailed();
        }
        return;
      }

      print('TokenManager.checkLoginAndExecute() - 用户已登录，执行回调函数');
      // 用户已登录，执行成功回调
      await onLoginSuccess();
    } catch (e) {
      print('TokenManager.checkLoginAndExecute() - 检查登录状态时发生错误: $e');
      // 发生错误时执行失败回调
      if (onLoginFailed != null) {
        await onLoginFailed();
      }
    }
  }

  // 检查登录状态，如果未登录则跳转登录页面并等待结果
  static Future<void> loginAndWait({
    required Future<void> Function() onLoginSuccess,
    Future<void> Function()? onLoginFailed,
  }) async {
    try {
      // 检查用户是否已登录
      final token = await TokenManager.getToken();
      print(
        'TokenManager.loginAndWait() - 获取到的token: ${token?.substring(0, token.length > 20 ? 20 : token.length)}...',
      );

      if (token == null || token.isEmpty) {
        // 用户未登录，跳转到登录页面并等待结果
        print('用户未登录，跳转到登录页面并等待登录结果');
        LoginManager.startLogin(forceNormalLogin: false);

        // 等待登录结果
        final loginResult = await waitForLoginResult();
        print('TokenManager.loginAndWait() - 登录结果: $loginResult');

        if (loginResult) {
          // 登录成功
          print('登录成功，执行成功回调');
          await onLoginSuccess();
        } else {
          // 登录失败
          print('登录失败，执行失败回调');
          if (onLoginFailed != null) {
            await onLoginFailed();
          }
        }
        return;
      }

      print('TokenManager.loginAndWait() - 用户已登录，直接执行回调函数');
      // 用户已登录，直接执行成功回调
      await onLoginSuccess();
    } catch (e) {
      print('TokenManager.loginAndWait() - 检查登录状态时发生错误: $e');
      // 发生错误时执行失败回调
      if (onLoginFailed != null) {
        await onLoginFailed();
      }
    }
  }

  // 等待登录结果
  static Future<bool> waitForLoginResult() async {
    if (_loginCompleter == null || _loginCompleter!.isCompleted) {
      _loginCompleter = Completer<bool>();
    }

    try {
      // 添加超时机制，避免永久等待
      return await _loginCompleter!.future.timeout(
        Duration(minutes: 5), // 5分钟超时
        onTimeout: () {
          print('登录等待超时，自动返回失败');
          _cleanupCompleter();
          return false;
        },
      );
    } catch (e) {
      print('等待登录结果时发生错误: $e');
      _cleanupCompleter();
      return false;
    }
  }

  // 完成登录结果
  static void completeLoginResult(bool result) {
    if (_loginCompleter != null && !_loginCompleter!.isCompleted) {
      _loginCompleter!.complete(result);
    }
    _cleanupCompleter();
  }

  // 取消登录等待（用于页面异常关闭时）
  static void cancelLoginWait() {
    if (_loginCompleter != null && !_loginCompleter!.isCompleted) {
      print('取消登录等待');
      _loginCompleter!.complete(false);
    }
    _cleanupCompleter();
  }

  static void _cleanupCompleter() {
    if (_loginCompleter != null) {
      _loginCompleter = null;
    }
  }

  // 退出登录
  static Future<void> logout() async {
    try {
      print('开始执行退出登录操作');

      // 1. 清理SharedPreferences中存储的数据
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_tokenKey);
      await prefs.remove(_userInfoKey);
      await prefs.remove(_biTokenKey);

      // 2. 清理HttpClient中的设置
      //TODO:改成清理provider中的token

      // 3. 取消任何等待中的登录操作
      cancelLoginWait();

      print('退出登录成功，已清理所有数据');
    } catch (e) {
      print('退出登录时发生错误: $e');
      rethrow;
    }
  }

  // 退出登录并跳转到登录页面
  static Future<void> logoutAndNavigateToLogin() async {
    try {
      await logout();

      // 跳转到登录页面，清除路由堆栈
      LoginManager.startLogin(forceNormalLogin: false);
      print('已跳转到登录页面');
    } catch (e) {
      print('退出登录并跳转时发生错误: $e');
      rethrow;
    }
  }

  // Map转json
  static String _encodeMap(Map<String, dynamic> map) =>
      map == null ? '' : json.encode(map);
  // json转Map
  static Map<String, dynamic> _decodeMap(String jsonStr) {
    try {
      return Map<String, dynamic>.from(json.decode(jsonStr));
    } catch (_) {
      return {};
    }
  }
}
