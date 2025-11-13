import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_module/utils/storage_util.dart';
import '../routes/route_name.dart';
import '../config/common_config.dart';

/// 原生通信桥接类
/// 用于处理 Flutter 与原生平台之间的通信
class NativeBridge {
  // 定义一个静态的 MethodChannel 实例，用于与原生平台通信
  // 通道名称应该与原生端保持一致
  static const MethodChannel _channel = MethodChannel(
    'com.cx.flutter.native/channel',
  );

  static Future<bool> navigateToVideoClip(List arrPath) async {
    try {
      // 构建发送给原生的参数
      final Map<String, dynamic> arguments = {'arrPath': arrPath};

      // 调用原生方法并获取结果
      final bool result = await _channel.invokeMethod(
        'navigateToVideoClip',
        arguments,
      );
      return result;
    } on PlatformException catch (e) {
      print('跳转到原生页面失败: ${e.message}');
      return false;
    } catch (e) {
      print('跳转到原生页面出现异常: $e');
      return false;
    }
  }

  static Future<String> navigateDuplicateRemovalp(String path,
      String outputPath, subtitle, selectedRemovalp, taskId, localWatermarkPath) async {
    try {
      // 构建发送给原生的参数
      final Map<String, dynamic> arguments = {
        'bgPath': path,
        'outputPath': outputPath,
        'subtitle': jsonEncode({
          'subtitles': subtitle['subtitles'].map((e) => e.toJson()).toList(),
          'font_default': subtitle['font_default']
        }),
        'selectedRemovalp': jsonEncode(selectedRemovalp),
        'taskId': taskId,
        'localWatermarkPath': localWatermarkPath
      };

      // 调用原生方法并获取结果
      final String result = await _channel.invokeMethod(
        'navigateDuplicateRemovalp',
        arguments,
      );
      return result;
    } on PlatformException catch (e) {
      print('跳转到原生页面失败: ${e.message}');
      return '';
    } catch (e) {
      print('跳转到原生页面出现异常: $e');
      return '';
    }
  }

  static Future<String> cancelDuplicateRemovalp(taskId) async {
    try {
      // 构建发送给原生的参数
      final Map<String, dynamic> arguments = {
        'taskId': taskId,
      };
      final result =
          await _channel.invokeMethod('cancelDuplicateRemovalp', arguments);
      return result;
    } on PlatformException catch (e) {
      print('调用原生cancelDuplicateRemovalp失败');
      return '';
    } catch (e) {
      return '';
    }
  }

  static Future<String> isNavigateToFlutter() async {
    try {
      final result = await _channel.invokeMethod('isNavigateToFlutter');
      return result;
    } on PlatformException catch (e) {
      print('跳转到原生页面失败: ${e.message}');
      return '';
    } catch (e) {
      print('跳转到原生页面出现异常: $e');
      return '';
    }
  }

  // 显示带输入框的对话框
  static Future<void> testLogin() async {
    final context = commonConfig.getGlobalKey.currentContext;
    if (context == null) return;
    TextEditingController nameController = TextEditingController();
    nameController.text =
        'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJhcHBpZCI6IjEwMDA5IiwiZXhwIjoxNzUzOTMwMjQ2LCJpYXQiOjE3NTEzMzgyNDYsImlkIjoxMDgwNjQwMiwia2lkIjoiQ0FTLURUSFoyRUhEUkgxQy1LRzM0Q0gifQ.4-Zg8dhV-5u0gK6Bw3ud6R-wF8Vn_wb8-FSKDjlhdMc';
    return showDialog<void>(
      context: context,
      barrierDismissible: false, // 用户必须点击按钮才能关闭对话框
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('请输入您的Token'),
          content: TextField(
            controller: nameController,
            decoration: const InputDecoration(hintText: '请输入您的Token'),
          ),
          actions: <Widget>[
            TextButton(
              child: const Text('取消'),
              onPressed: () {
                Navigator.of(context).pop();
              },
            ),
            TextButton(
              child: const Text('确定'),
              onPressed: () {
                String token = nameController.text;
                Map userInfo = {
                  'id': '10883293',
                  'token': token,
                  'nickname': '你很差',
                  'avatar':
                      'https://cdn-static.chanmama.com/sub-module/static-file/8/e/caaa4dc2fe',
                };
                StorageUtil.saveUserInfo(userInfo);
                Navigator.of(context).pop();
              },
            ),
          ],
        );
      },
    );
  }

  /// 打开用户登录
  static Future<void> openUserLogin() async {
    // 获取当前上下文
    final BuildContext? context = commonConfig.getGlobalKey.currentContext;
    if (context != null) {
      // 导航到登录页面
      Navigator.pushNamed(context, RouteName.login);
    } else {
      print('NativeBridge.openUserLogin: context为null，无法跳转到登录页面');
    }
  }

  /// 跳转到原生页面（原始方法，保持向后兼容）
  ///
  /// [url] - 要跳转的原生页面URL
  ///
  /// 返回一个 Future<bool>，表示跳转是否成功
  static Future<bool> navigateToNativePage(String url) async {
    try {
      // 构建发送给原生的参数
      final Map<String, dynamic> arguments = {'url': url};

      // 调用原生方法并获取结果
      final bool result = await _channel.invokeMethod(
        'navigateToNativePage',
        arguments,
      );
      return result;
    } on PlatformException catch (e) {
      debugPrint('跳转到原生页面失败: ${e.message}');
      return false;
    } catch (e) {
      debugPrint('跳转到原生页面出现异常: $e');
      return false;
    }
  }

  /// 使用Flutter路由进行导航
  static Future<bool> _navigateUsingFlutterRoute(String url) async {
    try {
      final BuildContext? context = commonConfig.getGlobalKey.currentContext;
      if (context != null) {
        await Navigator.pushNamed(
          context,
          '/h5_route_page',
          arguments: {'url': url},
        );
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('Flutter route navigation failed: $e');
      return false;
    }
  }

  /// 跳转到原生页面（带备选方案）
  ///
  /// [url] - 要跳转的URL
  ///
  /// 首先尝试使用原生跳转，如果失败则使用Flutter路由作为备选方案
  /// 返回一个 Future<bool>，表示跳转是否成功
  static Future<bool> navigateToNativePageWithFallback(String url) async {
    try {
      // 首先尝试原生跳转
      final bool nativeResult = await navigateToNativePage(url);
      if (nativeResult) {
        return true;
      }

      // 原生跳转失败，使用Flutter路由
      debugPrint('Native navigation failed, using Flutter route fallback');
      return await _navigateUsingFlutterRoute(url);
    } catch (e) {
      // 原生方法不存在或异常，使用Flutter路由
      debugPrint('Native navigation not available, using Flutter route: $e');
      return await _navigateUsingFlutterRoute(url);
    }
  }
}
