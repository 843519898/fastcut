import 'package:dio/dio.dart';
import '../../../utils/storage_util.dart';
import 'package:uuid/uuid.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_module/pages/vip/buy_vip_sheet.dart';
import 'package:flutter_module/utils/event_bus.dart';
import 'package:flutter_module/pages/chandou_center/buy_chandou_sheet.dart';
import 'package:flutter_module/components/gradient_widget/gradient_widget.dart';
import 'package:flutter_module/components/gradient_widget/gradient_presets.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../../../config/common_config.dart';
import 'package:flutter_module/components/full_screen_loading.dart';

class HeaderInterceptors extends InterceptorsWrapper {
  // 弹窗状态管理
  static bool _isVipDialogShowing = false;
  static bool _isChandouDialogShowing = false;
  static bool _isPurchaseDialogShowing = false;

  String generateClientId() {
    final uuid = Uuid().v4(); // 生成UUID
    // 取UUID的哈希值并转换为10位数字
    final hash = uuid.hashCode.abs();
    return (hash % 9000000000 + 1000000000).toString();
  }

  /// 显示购买完成确认弹窗
  Future<void> _showPurchaseCompletionDialog(
      BuildContext context, String type) async {
    // 防止重复弹出购买确认弹窗
    if (_isPurchaseDialogShowing) {
      print('购买确认弹窗已经在显示中，跳过');
      return;
    }

    _isPurchaseDialogShowing = true;

    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            width: 300.w,
            padding: EdgeInsets.all(24.w),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16.w),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '是否完成购买?',
                  style: TextStyle(
                    fontSize: 18.sp,
                    fontWeight: FontWeight.bold,
                    color: Colors.black,
                  ),
                ),
                SizedBox(height: 24.h),
                Column(
                  children: [
                    // 确定按钮 - 使用渐变色
                    GradientWidget(
                      colors: GradientPresets.bluePurple,
                      borderRadius: BorderRadius.circular(8.w),
                      width: double.infinity,
                      height: 50.h,
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(8.w),
                          onTap: () {
                            Navigator.of(context).pop();
                            _isPurchaseDialogShowing = false;
                            // 发送重试事件
                            EventBus().emit('retryDigitalVideoGeneration', {});
                          },
                          child: Center(
                            child: Text(
                              '确定',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16.sp,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: 10.h),
                    // 取消按钮
                    Container(
                      width: double.infinity,
                      height: 40.h,
                      child: TextButton(
                        onPressed: () {
                          Navigator.of(context).pop();
                          _isPurchaseDialogShowing = false;
                          // 发送取消事件
                          EventBus().emit('cancelDigitalVideoGeneration', {});
                        },
                        style: TextButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8.w),
                          ),
                        ),
                        child: Text(
                          '取消',
                          style: TextStyle(
                            color: Color(0xFF999999),
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // 请求拦截
  @override
  onRequest(RequestOptions options, handler) async {
    // options.baseUrl = ''; // 不要覆盖在 _initDio 中设置的 baseUrl
    // 添加固定请求头
    options.headers['x-platform-id'] = Platform.isIOS ? '10066' : '10065';
    options.headers['x-client-id'] = generateClientId();
    final packageInfo = await PackageInfo.fromPlatform();

    options.headers['User-Agent'] =
        Platform.isIOS ? 'chankuaijian-ios/${packageInfo.version}' : 'chankuaijian-android/${packageInfo.version}';

    String token = '';
    print(options.extra);
    final Map userInfo = await StorageUtil.getUserInfo();
    token = userInfo['token'] ?? '';
    final String strogeToken = await StorageUtil.getToken();
    print('token-authorization:$token');
    print('strogeToken:$strogeToken');

    // 检查是否为发送验证码的API，这些API不需要token
    final publicApis = [
      '/v2/cas/sendcode',
      '/v2/ucenter/sendChangeCode',
      '/v2/cas/authorize'
    ];
    bool isPublicApi = publicApis.any((api) =>
        options.path.contains(api) || options.uri.toString().contains(api));

    if (isPublicApi) {
      print('发送验证码API，不需要token');
      // 对于公开API，不设置token或设置为空
    } else {
      // 从用户信息中获取token并设置到请求头
      final finalToken = token != '' ? token : strogeToken;
      if (finalToken.isNotEmpty) {
        options.headers['x-authorization-cx'] = finalToken;
      }
    }

    options.headers['x-channel-id'] = Platform.isIOS ? 2 : 1;

    return handler.next(options);
  }

  // 响应拦截
  // @override
  // onResponse(response, handler) {
  //   // Do something with response data
  //   return handler.next(jsonDecode(jsonEncode(response))); // continue
  // }
  //
  // // 请求失败拦截
  @override
  onError(err, handler) async {
    // final context = NativeBridge.navigatorKey.currentContext;
    // if (context == null) {
    //   print('Context is null from native call');
    //   return;
    // }
    print('网络请求错误：${err.response}');

    if (err.response == null) {
      print('响应为空，可能是网络连接问题');
      return handler.next(err);
    }

    Response<dynamic> response = err.response!;
    dynamic res;

    try {
      // 检查响应数据是否为空或者为null
      if (response.data == null || response.data.toString().isEmpty) {
        print('响应数据为空');
        return handler.next(err);
      }

      // 尝试解析JSON
      if (response.data is String) {
        res = jsonDecode(response.data);
      } else {
        res = response.data;
      }
      print('解析后的响应数据：${res}');
    } catch (e) {
      print('JSON解析失败：$e');
      print('原始响应数据：${response.data}');
      return handler.next(err);
    }

    // EventBus().emit('vip_purchase', VipEvent(success: true));
    Future.delayed(Duration(milliseconds: 300), () async {
      if (res != null && (res['code'] == 4001 || res['code'] == '4001')) {
        // 防止重复弹出会员弹窗
        if (_isVipDialogShowing) {
          print('会员弹窗已经在显示中，跳过');
          return handler.next(err);
        }

        try {
          _isVipDialogShowing = true;
          // 发送中断loading进度的事件
          EventBus().emit('pauseLoadingProgress', {});
          FullScreenLoading.hide(commonConfig.getGlobalKey.currentContext!);

          await BuyVipSheet.show(
            commonConfig.getGlobalKey.currentContext!,
            onClose: () async {
              _isVipDialogShowing = false;
              EventBus().emit('closeVipDialog', {});
              print('关闭会员弹窗');

              // 显示购买完成确认弹窗
              await _showPurchaseCompletionDialog(
                  commonConfig.getGlobalKey.currentContext!, 'vip');
            },
            onOk: () {
              print('打开会员弹窗成功');
            },
          );
        } catch (e) {
          _isVipDialogShowing = false;
          print('打开会员弹窗失败: $e');
        }
      } else if (res != null &&
          (res['code'] == 4002 || res['code'] == '4002')) {
        // 防止重复弹出蝉豆弹窗
        if (_isChandouDialogShowing) {
          print('蝉豆弹窗已经在显示中，跳过');
          return handler.next(err);
        }

        try {
          _isChandouDialogShowing = true;
          // 发送中断loading进度的事件
          EventBus().emit('pauseLoadingProgress', {});
          FullScreenLoading.hide(commonConfig.getGlobalKey.currentContext!);

          await BuyChandouSheet.show(
            commonConfig.getGlobalKey.currentContext!,
            onClose: () async {
              _isChandouDialogShowing = false;
              print('关闭蝉豆弹窗');

              // 显示购买完成确认弹窗
              await _showPurchaseCompletionDialog(
                  commonConfig.getGlobalKey.currentContext!, 'chandou');
            },
            onOk: () {
              print('打开蝉豆弹窗成功');
            },
          );
        } catch (e) {
          _isChandouDialogShowing = false;
          print('打开蝉豆弹窗失败: $e');
        }
      } else if (err.response?.statusCode != 200) {
        // 直接尝试获取响应中的msg
        String errorMsg = '';
        try {
          if (res != null && res['msg'] != null) {
            errorMsg = res['msg'];
          } else {
            errorMsg = 'Server Error';
          }
        } catch (e) {
          errorMsg = 'Server Error';
        }
        Fluttertoast.showToast(
          msg: errorMsg,
          toastLength: Toast.LENGTH_SHORT,
          gravity: ToastGravity.CENTER,
          timeInSecForIosWeb: 1,
          fontSize: 16.0,
        );
      }
    });
    return handler.next(err); //continue
  }
}
