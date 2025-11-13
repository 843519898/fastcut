import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'ios_payment_handler.dart';
import 'android_payment_handler.dart';

// 支付方式枚举
enum PaymentMethod {
  applePay, // Apple Pay (仅iOS)
  inAppPurchase, // 内购支付 (iOS/Android)
  alipay, // 支付宝 (仅Android)
  wechatPay, // 微信支付 (仅Android)
}

// 支付结果
class PaymentResult {
  final bool success;
  final String? message;
  final String? transactionId;
  final dynamic data;

  PaymentResult({
    required this.success,
    this.message,
    this.transactionId,
    this.data,
  });

  PaymentResult.success({this.transactionId, this.data})
      : success = true,
        message = null;

  PaymentResult.failure(this.message)
      : success = false,
        transactionId = null,
        data = null;
}

// 支付参数
class PaymentParams {
  final String orderId;
  final double amount;
  final String title;
  final String description;
  final Map<String, dynamic>? extra;

  PaymentParams({
    required this.orderId,
    required this.amount,
    required this.title,
    required this.description,
    this.extra,
  });
}

/// 统一支付管理器
///
/// 严格按照平台限制进行支付方式隔离：
/// - iOS: 仅支持 Apple Pay 和内购，严禁第三方支付
/// - Android: 支持微信支付、支付宝支付和内购
class PaymentManager {
  static PaymentManager? _instance;

  PaymentManager._internal();

  static PaymentManager get instance {
    _instance ??= PaymentManager._internal();
    return _instance!;
  }

  /// 获取当前平台支持的支付方式
  List<PaymentMethod> getSupportedPaymentMethods() {
    if (Platform.isIOS) {
      return [
        PaymentMethod.applePay,
        PaymentMethod.inAppPurchase,
      ];
    } else if (Platform.isAndroid) {
      return [
        PaymentMethod.alipay,
        PaymentMethod.wechatPay,
        PaymentMethod.inAppPurchase,
      ];
    }
    return [];
  }

  /// 检查支付方式是否在当前平台可用
  bool isPaymentMethodSupported(PaymentMethod method) {
    final supported = getSupportedPaymentMethods();
    return supported.contains(method);
  }

  /// 统一支付入口
  ///
  /// 根据平台和支付方式自动路由到对应的实现
  Future<PaymentResult> pay({
    required PaymentMethod method,
    required PaymentParams params,
    BuildContext? context,
  }) async {
    // 严格的平台检查
    if (!isPaymentMethodSupported(method)) {
      final platformName = Platform.isIOS ? 'iOS' : 'Android';
      final methodName = _getPaymentMethodName(method);

      final errorMsg = '支付方式 $methodName 在 $platformName 平台不被支持';

      // 如果是iOS尝试使用第三方支付，给出严重警告
      if (Platform.isIOS &&
          (method == PaymentMethod.alipay ||
              method == PaymentMethod.wechatPay)) {
        Fluttertoast.showToast(
          msg: '❌ 严重警告：iOS平台禁止使用第三方支付！违反Apple Store规则！',
          toastLength: Toast.LENGTH_LONG,
          gravity: ToastGravity.CENTER,
          backgroundColor: Colors.red,
          textColor: Colors.white,
        );
      }

      return PaymentResult.failure(errorMsg);
    }

    try {
      switch (method) {
        case PaymentMethod.applePay:
          return await _processApplePay(params, context);
        case PaymentMethod.inAppPurchase:
          return await _processInAppPurchase(params, context);
        case PaymentMethod.alipay:
          return await _processAlipay(params, context);
        case PaymentMethod.wechatPay:
          return await _processWechatPay(params, context);
      }
    } catch (e) {
      return PaymentResult.failure('支付过程发生错误: ${e.toString()}');
    }
  }

  /// Apple Pay支付处理 (仅iOS)
  Future<PaymentResult> _processApplePay(
      PaymentParams params, BuildContext? context) async {
    if (!Platform.isIOS) {
      return PaymentResult.failure('Apple Pay仅在iOS平台可用');
    }

    try {
      return await IOSPaymentHandler.instance.processApplePay(params);
    } catch (e) {
      return PaymentResult.failure('Apple Pay支付失败: ${e.toString()}');
    }
  }

  /// 内购支付处理 (iOS/Android)
  Future<PaymentResult> _processInAppPurchase(
      PaymentParams params, BuildContext? context) async {
    try {
      if (Platform.isIOS) {
        // iOS使用flutter_store_kit
        return await _processIOSInAppPurchase(params);
      } else if (Platform.isAndroid) {
        // Android使用in_app_purchase
        return await _processAndroidInAppPurchase(params);
      }

      return PaymentResult.failure('当前平台不支持内购');
    } catch (e) {
      return PaymentResult.failure('内购支付失败: ${e.toString()}');
    }
  }

  /// iOS内购处理
  Future<PaymentResult> _processIOSInAppPurchase(PaymentParams params) async {
    try {
      return await IOSPaymentHandler.instance.processInAppPurchase(params);
    } catch (e) {
      return PaymentResult.failure('iOS内购失败: ${e.toString()}');
    }
  }

  /// Android内购处理
  Future<PaymentResult> _processAndroidInAppPurchase(
      PaymentParams params) async {
    try {
      return await AndroidPaymentHandler.instance.processInAppPurchase(params);
    } catch (e) {
      return PaymentResult.failure('Android内购失败: ${e.toString()}');
    }
  }

  /// 支付宝支付处理 (仅Android)
  Future<PaymentResult> _processAlipay(
      PaymentParams params, BuildContext? context) async {
    if (!Platform.isAndroid) {
      return PaymentResult.failure('支付宝支付仅在Android平台可用');
    }

    try {
      // 检查支付宝是否安装
      final isAlipayInstalled = await AndroidPaymentHandler.instance.isAlipayAvailable();
      if (!isAlipayInstalled) {
        // 显示Toast提示
        Fluttertoast.showToast(
          msg: '未安装支付宝，请先安装支付宝应用',
          toastLength: Toast.LENGTH_SHORT,
          gravity: ToastGravity.CENTER,
          timeInSecForIosWeb: 2,
          backgroundColor: Colors.red,
          textColor: Colors.white,
          fontSize: 16.0
        );
        return PaymentResult.failure('未安装支付宝，请先安装支付宝应用');
      }
      
      return await AndroidPaymentHandler.instance.processAlipay(params);
    } catch (e) {
      return PaymentResult.failure('支付宝支付失败: ${e.toString()}');
    }
  }

  /// 微信支付处理 (仅Android)
  Future<PaymentResult> _processWechatPay(
      PaymentParams params, BuildContext? context) async {
    if (!Platform.isAndroid) {
      return PaymentResult.failure('微信支付仅在Android平台可用');
    }

    try {
      return await AndroidPaymentHandler.instance.processWechatPay(params);
    } catch (e) {
      return PaymentResult.failure('微信支付失败: ${e.toString()}');
    }
  }

  /// 获取支付方式显示名称
  String _getPaymentMethodName(PaymentMethod method) {
    switch (method) {
      case PaymentMethod.applePay:
        return 'Apple Pay';
      case PaymentMethod.inAppPurchase:
        return '内购支付';
      case PaymentMethod.alipay:
        return '支付宝支付';
      case PaymentMethod.wechatPay:
        return '微信支付';
    }
  }

  /// 获取支付方式图标
  String getPaymentMethodIcon(PaymentMethod method) {
    switch (method) {
      case PaymentMethod.applePay:
        return '🍎';
      case PaymentMethod.inAppPurchase:
        return '💳';
      case PaymentMethod.alipay:
        return '💙';
      case PaymentMethod.wechatPay:
        return '💚';
    }
  }

  /// 检查支付环境
  Future<Map<String, bool>> checkPaymentEnvironment() async {
    final result = <String, bool>{};

    if (Platform.isIOS) {
      // 检查iOS支付环境
      final iosHandler = IOSPaymentHandler.instance;
      result['apple_pay_available'] = await iosHandler.isApplePayAvailable();
      result['ios_iap_available'] = await iosHandler.isInAppPurchaseAvailable();
      result['wechat_login_available'] = true; // fluwx可用于登录
    } else if (Platform.isAndroid) {
      // 检查Android支付环境
      final androidHandler = AndroidPaymentHandler.instance;
      result['alipay_available'] = await androidHandler.isAlipayAvailable();
      result['wechat_pay_available'] =
          await androidHandler.isWechatPayAvailable();
      result['android_iap_available'] =
          await androidHandler.isInAppPurchaseAvailable();
      result['wechat_login_available'] = true; // fluwx可用于登录
    }

    return result;
  }

  /// 初始化支付管理器
  Future<void> initialize() async {
    try {
      if (Platform.isIOS) {
        await IOSPaymentHandler.instance.initialize();
      } else if (Platform.isAndroid) {
        await AndroidPaymentHandler.instance.initialize();
      }
      print('支付管理器初始化成功');
    } catch (e) {
      print('支付管理器初始化失败: $e');
      throw e;
    }
  }

  /// 清理资源
  void dispose() {
    if (Platform.isIOS) {
      IOSPaymentHandler.instance.dispose();
    } else if (Platform.isAndroid) {
      AndroidPaymentHandler.instance.dispose();
    }
  }
}
