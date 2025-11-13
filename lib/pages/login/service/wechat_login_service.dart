import 'dart:async';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:flutter/material.dart';
import 'package:fluwx/fluwx.dart';
import '../../../config/third_party_config.dart';
import '../../../config/common_config.dart';
import '../loginApi/login_api.dart';
import 'login_manager.dart';
import '../../../routes/route_name.dart';
import '../../../services/common_service.dart';
import '../../../provider/user_provider.dart';
import 'package:provider/provider.dart';
import '../../../utils/tool/token_manager.dart';

/// 微信登录服务
class WechatLoginService {
  static final WechatLoginService _instance = WechatLoginService._internal();
  factory WechatLoginService() => _instance;
  WechatLoginService._internal();

  final Fluwx _fluwx = Fluwx();
  Completer<String>? _loginCompleter;

  /// 初始化微信SDK
  Future<void> initWechatSdk() async {
    try {
      await _fluwx.registerApi(
        appId: ThirdPartyConfig.currentWechatAppId,
        universalLink: ThirdPartyConfig.wechatUniversalLink,
      );

      // 监听微信授权回调
      _fluwx.addSubscriber((response) {
        if (response is WeChatAuthResponse) {
          _handleWechatAuthResponse(response);
        }
      });

      print('微信SDK初始化成功');
    } catch (e) {
      print('微信SDK初始化失败: $e');
      throw Exception('微信SDK初始化失败: $e');
    }
  }

  /// 处理微信授权响应
  void _handleWechatAuthResponse(WeChatAuthResponse response) {
    print('微信授权响应: ${response.toString()}');

    if (_loginCompleter == null || _loginCompleter!.isCompleted) {
      print('没有等待中的登录请求');
      return;
    }

    if (response.isSuccessful && response.code != null) {
      print('微信授权成功，授权码: ${response.code}');
      _loginCompleter!.complete(response.code!);
    } else {
      print('微信授权失败: ${response.errStr}');
      _loginCompleter!.completeError(Exception(response.errStr ?? '微信授权失败'));
    }
  }

  /// 开始微信登录
  Future<void> login() async {
    try {
      print('开始微信登录...');

      // 检查微信是否已安装
      final isInstalled = await _fluwx.isWeChatInstalled;
      if (!isInstalled) {
        Fluttertoast.showToast(msg: '请先安装微信客户端');
        return;
      }

      // 创建登录完成器
      _loginCompleter = Completer<String>();

      // 发起微信授权
      print('发起微信授权请求...');
      await _fluwx.authBy(
        which: NormalAuth(
          scope: 'snsapi_userinfo',
          state: 'wechat_sdk_demo_test',
        ),
      );

      // 等待授权结果，设置30秒超时
      final authCode = await _loginCompleter!.future.timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          throw Exception('微信授权超时，请重试');
        },
      );

      print('获取到授权码: $authCode');

      // 直接调用后端登录接口
      await _callWechatLoginApi(authCode);
    } catch (e) {
      print('微信登录失败: $e');
      Fluttertoast.showToast(msg: '微信登录失败: ${e.toString()}');
      rethrow;
    } finally {
      _loginCompleter = null;
    }
  }

  /// 调用后端微信登录接口
  Future<void> _callWechatLoginApi(String authCode) async {
    try {
      print('调用wechatLogin API，参数: code=$authCode, channel_id=10066');

      final response = await CASApi.wechatLogin(
        code: authCode,
        channel_id: "10066",
      );

      print('wechatLogin API响应: code=${response.code}, msg=${response.msg}');
      if (response.code == 50009) {
        //跳转手机号绑定页面
        final navigatorState = commonConfig.getGlobalKey.currentState;
        if (navigatorState != null && navigatorState.mounted) {
          navigatorState.pushNamed(
            RouteName.bindPhone,
            arguments: {'unionid': response.unionid},
          );
        }
      } else if (response.data?.token?.isNotEmpty == true) {
        // 如果API返回的是嵌套格式，需要提取data部分
        final userData = response.data;

        // 获取context并检查有效性
        final context = commonConfig.getGlobalKey.currentContext;
        if (context != null) {
          // 获取当前Provider中的基本信息（token等）
          final userProvider =
              Provider.of<UserProvider>(context, listen: false);
          final currentInfo = Map<String, dynamic>.from(userProvider.userInfo);

          // 合并基本信息和详细信息
          final completeUserInfo = {
            ...currentInfo,
            ...userData?.toUserProviderJson() ?? {},
          };

          await userProvider.updateUserInfo(completeUserInfo);

// 通知等待登录结果的调用者：登录成功
          //加延迟，确保比token设置的慢，不然直接发送给H5会导致重复弹出登录
          await Future.delayed(const Duration(milliseconds: 1000));
          TokenManager.completeLoginResult(true);

          Navigator.of(context).popUntil((route) {
            // 返回到不是登录相关的页面
            final routeName = route.settings.name;
            return routeName != RouteName.bindPhone &&
                routeName != RouteName.forgotPasswordCode &&
                routeName != RouteName.normalLogin &&
                routeName != RouteName.login;
          });
        }
        print('微信登录成功！');
        Fluttertoast.showToast(msg: '微信登录成功');
      } else {
        throw Exception('未获取到有效的CAS token');
      }
    } catch (e) {
      print('调用wechatLogin API失败: $e');
      throw Exception('登录失败：$e');
    }
  }

  /// 释放资源
  void dispose() {
    if (_loginCompleter != null && !_loginCompleter!.isCompleted) {
      _loginCompleter!.completeError(Exception('登录已取消'));
    }
    _loginCompleter = null;
  }
}
