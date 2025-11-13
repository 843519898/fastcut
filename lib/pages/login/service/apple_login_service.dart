import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:flutter/material.dart';
import 'package:crypto/crypto.dart';
import 'dart:convert';
import 'dart:math';
import '../../../config/common_config.dart';

import '../../../routes/route_name.dart';
import '../../../services/common_service.dart';
import '../../../provider/user_provider.dart';
import 'package:provider/provider.dart';
import '../../../utils/tool/token_manager.dart';

/// Apple登录结果
class AppleLoginResult {
  final String identityToken;
  final String? authorizationCode;
  final String? userIdentifier;
  final String? givenName;
  final String? familyName;
  final String? email;
  final String? state;

  AppleLoginResult({
    required this.identityToken,
    this.authorizationCode,
    this.userIdentifier,
    this.givenName,
    this.familyName,
    this.email,
    this.state,
  });
}

/// Apple登录服务
class AppleLoginService {
  static final AppleLoginService _instance = AppleLoginService._internal();
  factory AppleLoginService() => _instance;
  AppleLoginService._internal();

  /// 检查设备是否支持Apple登录
  Future<bool> isAppleSignInAvailable() async {
    try {
      return await SignInWithApple.isAvailable();
    } catch (e) {
      print('检查Apple登录支持异常: $e');
      return false;
    }
  }

  /// 生成随机状态字符串（用于安全验证）
  String _generateState() {
    final random = Random.secure();
    const chars =
        'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    return List.generate(32, (index) => chars[random.nextInt(chars.length)])
        .join();
  }

  /// 生成nonce（用于防重放攻击）
  String _generateNonce() {
    final random = Random.secure();
    const chars =
        'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    return List.generate(32, (index) => chars[random.nextInt(chars.length)])
        .join();
  }

  /// SHA256哈希
  String _sha256Hash(String input) {
    final bytes = utf8.encode(input);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  /// 执行Apple登录
  Future<AppleLoginResult?> signInWithApple() async {
    try {
      // 检查设备支持
      bool isSupported = await isAppleSignInAvailable();
      print('Apple登录支持检查: $isSupported');

      if (!isSupported) {
        Fluttertoast.showToast(
          msg: '当前设备不支持Apple登录',
          toastLength: Toast.LENGTH_SHORT,
          gravity: ToastGravity.CENTER,
          backgroundColor: Colors.black87,
          textColor: Colors.white,
        );
        return null;
      }

      print('开始Apple登录流程...');

      // 生成nonce和state
      final nonce = _generateNonce();
      final state = _generateState();
      final hashedNonce = _sha256Hash(nonce);

      // 请求Apple登录
      final credential = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: hashedNonce,
        state: state,
      );
      return AppleLoginResult(
        identityToken: credential.identityToken ?? '',
        authorizationCode: credential.authorizationCode,
        userIdentifier: credential.userIdentifier,
        givenName: credential.givenName,
        familyName: credential.familyName,
        email: credential.email,
        state: credential.state,
      );
    } on SignInWithAppleAuthorizationException catch (e) {
      print('=== Apple登录授权异常详情 ===');
      print('错误码: ${e.code}');
      print('错误信息: ${e.message}');
      print('================');

      String errorMessage;
      String debugInfo = '';

      switch (e.code) {
        case AuthorizationErrorCode.canceled:
          errorMessage = '用户取消了Apple登录';
          break;
        case AuthorizationErrorCode.failed:
          errorMessage = 'Apple登录失败';
          debugInfo = '请检查网络连接和Apple ID状态';
          break;
        case AuthorizationErrorCode.invalidResponse:
          errorMessage = 'Apple登录响应无效';
          debugInfo = '服务器响应格式错误';
          break;
        case AuthorizationErrorCode.notHandled:
          errorMessage = 'Apple登录未处理';
          debugInfo = '应用配置可能有问题';
          break;
        case AuthorizationErrorCode.unknown:
          errorMessage = 'Apple登录配置错误';
          debugInfo =
              '请检查：1)Bundle ID配置 2)真机测试 3)Sign in with Apple能力 4)开发者账号状态';
          break;
        default:
          errorMessage = 'Apple登录异常';
          debugInfo = '未知错误类型';
      }

      print('用户友好错误信息: $errorMessage');
      print('调试信息: $debugInfo');

      if (e.code != AuthorizationErrorCode.canceled) {
        Fluttertoast.showToast(
          msg: errorMessage,
          toastLength: Toast.LENGTH_LONG,
          gravity: ToastGravity.CENTER,
          backgroundColor: Colors.black87,
          textColor: Colors.white,
        );
      }

      return null;
    } catch (e) {
      print('Apple登录异常: $e');
      Fluttertoast.showToast(
        msg: 'Apple登录异常',
        toastLength: Toast.LENGTH_SHORT,
        gravity: ToastGravity.CENTER,
        backgroundColor: Colors.black87,
        textColor: Colors.white,
      );
      return null;
    }
  }

  /// 获取Apple登录凭据状态
  Future<CredentialState> getCredentialState(String userIdentifier) async {
    try {
      return await SignInWithApple.getCredentialState(userIdentifier);
    } catch (e) {
      print('获取Apple登录凭据状态异常: $e');
      return CredentialState.notFound;
    }
  }

  /// 检查用户是否已经通过Apple登录
  Future<bool> isUserLoggedInWithApple(String userIdentifier) async {
    try {
      final state = await getCredentialState(userIdentifier);
      return state == CredentialState.authorized;
    } catch (e) {
      print('检查Apple登录状态异常: $e');
      return false;
    }
  }

  /// 开始Apple登录
  Future<void> login() async {
    try {
      print('开始Apple登录...');

      // 检查Apple登录可用性
      bool isAvailable = await isAppleSignInAvailable();
      if (!isAvailable) {
        Fluttertoast.showToast(msg: '当前设备不支持Apple登录');
        return;
      }

      // 发起Apple登录
      final result = await signInWithApple();

      if (result != null && result.authorizationCode != null) {
        print('获取到授权码: ${result.authorizationCode}');

        // 直接调用后端登录接口
        await _callAppleLoginApi(result.authorizationCode ?? '');
      } else {
        throw Exception('Apple登录失败或被取消');
      }
    } catch (e) {
      print('Apple登录失败: $e');
      Fluttertoast.showToast(msg: 'Apple登录失败: ${e.toString()}');
      rethrow;
    }
  }

  /// 调用后端Apple登录接口
  Future<void> _callAppleLoginApi(String authorizationCode) async {
    try {
      print('调用casAppleLogin API，参数: code=$authorizationCode');

      final response = await casAppleLogin({
        'code': authorizationCode,
      });

      final dynamic responseData = response is Map ? response : null;
      print('Apple登录API响应: $responseData');

      if (responseData != null) {
        final code = responseData['code'];

        if (code == 50010) {
          // 需要绑定手机号，跳转到绑定页面
          final navigatorState = commonConfig.getGlobalKey.currentState;
          if (navigatorState != null && navigatorState.mounted) {
            navigatorState.pushNamed(
              RouteName.appleBindPhone,
              arguments: {'state': responseData['data']},
            );
          }
        } else if (responseData['data']?['token']?.isNotEmpty == true) {
          // 登录成功，有token
          final userData = responseData['data'];
          await _handleLoginSuccess(userData);
        } else {
          throw Exception(responseData['msg'] ?? '未获取到有效的token');
        }
      } else {
        throw Exception('API响应格式错误');
      }
    } catch (e) {
      print('调用Apple登录API失败: $e');
      throw Exception('登录失败：$e');
    }
  }

  /// 处理登录成功
  Future<void> _handleLoginSuccess(Map<String, dynamic> userData) async {
    try {
      // 获取context并检查有效性
      final context = commonConfig.getGlobalKey.currentContext;
      if (context != null) {
        // 获取当前Provider中的基本信息
        final userProvider = Provider.of<UserProvider>(context, listen: false);
        final currentInfo = Map<String, dynamic>.from(userProvider.userInfo);

        // 合并基本信息和详细信息
        final completeUserInfo = {
          ...currentInfo,
          ...userData,
        };

        await userProvider.updateUserInfo(completeUserInfo);

        // 通知等待登录结果的调用者：登录成功
        // 加延迟，确保比token设置的慢，不然直接发送给H5会导致重复弹出登录
        await Future.delayed(const Duration(milliseconds: 1000));
        TokenManager.completeLoginResult(true);

        Navigator.of(context).popUntil((route) {
          // 返回到不是登录相关的页面
          final routeName = route.settings.name;
          return routeName != RouteName.appleBindPhone &&
              routeName != RouteName.appleBindPhoneCode &&
              routeName != RouteName.forgotPasswordCode &&
              routeName != RouteName.normalLogin &&
              routeName != RouteName.login;
        });

        print('Apple登录成功！');
        Fluttertoast.showToast(msg: 'Apple登录成功');
      }
    } catch (e) {
      print('处理Apple登录成功异常: $e');
      throw Exception('登录后处理失败：$e');
    }
  }
}
