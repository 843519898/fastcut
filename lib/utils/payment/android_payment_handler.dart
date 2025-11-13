import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../../services/vip.dart';
import 'payment_manager.dart';

/// Android平台支付处理器
///
/// 支持多种支付方式：
/// - 支付宝支付
/// - 微信支付（通过原生实现）
/// - Google Play内购
class AndroidPaymentHandler {
  static AndroidPaymentHandler? _instance;

  AndroidPaymentHandler._internal();

  static AndroidPaymentHandler get instance {
    _instance ??= AndroidPaymentHandler._internal();
    return _instance!;
  }

  // MethodChannel用于调用Android原生微信支付
  static const MethodChannel _wechatPayChannel =
      MethodChannel('com.chankuaijian.fastcut/wechat_pay');

  // MethodChannel用于调用Android原生支付宝支付
  static const MethodChannel _alipayChannel =
      MethodChannel('com.chanke.creation/alipay');

  // Google Play内购相关
  late InAppPurchase _inAppPurchase;
  bool _isInAppPurchaseAvailable = false;

  bool _isInitialized = false;

  /// 初始化Android支付环境
  Future<void> initialize() async {
    if (!Platform.isAndroid) {
      throw UnsupportedError('AndroidPaymentHandler只能在Android平台使用');
    }

    if (_isInitialized) return;

    try {
      // 初始化Google Play内购
      _inAppPurchase = InAppPurchase.instance;
      _isInAppPurchaseAvailable = await _inAppPurchase.isAvailable();

      // 设置微信支付原生方法调用
      _wechatPayChannel.setMethodCallHandler(_handleWechatPayNativeCall);

      _isInitialized = true;

      print('Android支付环境初始化成功');
    } catch (e) {
      print('Android支付环境初始化失败: $e');
      throw Exception('Android支付环境初始化失败: $e');
    }
  }

  /// 支付宝支付处理
  Future<PaymentResult> processAlipay(PaymentParams params) async {
    if (!Platform.isAndroid) {
      return PaymentResult.failure('支付宝支付仅在Android平台可用');
    }

    try {
      await initialize();

      // 从参数中获取支付字符串
      final payString = params.extra?['pay_string'] as String?;
      if (payString == null) {
        return PaymentResult.failure('缺少支付宝支付参数');
      }

      // 检查支付宝是否安装
      final isAlipayInstalled =
          await _alipayChannel.invokeMethod('isAlipayInstalled');
      if (isAlipayInstalled != true) {
        return PaymentResult.failure('未安装支付宝，请先安装支付宝应用');
      }

      // 发起支付宝支付
      final payResult = await _alipayChannel.invokeMethod('pay', {
        'payInfo': payString,
      }) as Map<dynamic, dynamic>;

      print('支付宝支付结果: $payResult');

      // 解析支付结果
      if (payResult != null && payResult['success'] == true) {
        return PaymentResult.success(
          transactionId: 'alipay_${DateTime.now().millisecondsSinceEpoch}',
          data: {
            'method': 'alipay',
            'result': payResult,
          },
        );
      } else {
        final errorMsg = payResult?['memo'] ?? '支付宝支付失败';
        return PaymentResult.failure(errorMsg);
      }
    } catch (e) {
      return PaymentResult.failure('支付宝支付失败: ${e.toString()}');
    }
  }

  /// 微信支付处理（通过原生实现）
  Future<PaymentResult> processWechatPay(PaymentParams params) async {
    if (!Platform.isAndroid) {
      return PaymentResult.failure('微信支付仅在Android平台可用');
    }

    try {
      await initialize();

      // 检查微信是否安装
      final isWechatInstalled = await _isWechatInstalled();
      if (!isWechatInstalled) {
        return PaymentResult.failure('未安装微信，请先安装微信应用');
      }

      // 从参数中获取微信支付参数
      final wechatPayParams =
          params.extra?['wechat_pay_params'] as Map<String, dynamic>?;
      if (wechatPayParams == null) {
        return PaymentResult.failure('缺少微信支付参数');
      }

      // 调用原生微信支付
      final result =
          await _wechatPayChannel.invokeMethod('pay', wechatPayParams);

      print('微信支付结果: $result');

      // 解析支付结果
      if (result != null && result['errCode'] == 0) {
        return PaymentResult.success(
          transactionId: 'wechat_pay_${DateTime.now().millisecondsSinceEpoch}',
          data: {
            'method': 'wechat_pay',
            'result': result,
          },
        );
      } else {
        final errorMsg = result?['errStr'] ?? '微信支付失败';
        return PaymentResult.failure(errorMsg);
      }
    } catch (e) {
      return PaymentResult.failure('微信支付失败: ${e.toString()}');
    }
  }

  /// Android内购支付处理
  Future<PaymentResult> processInAppPurchase(PaymentParams params) async {
    if (!Platform.isAndroid) {
      return PaymentResult.failure('Android内购仅在Android平台可用');
    }

    try {
      await initialize();

      if (!_isInAppPurchaseAvailable) {
        return PaymentResult.failure('Google Play内购服务不可用');
      }

      // 从参数中获取产品ID
      final productId = params.extra?['product_id'] as String?;
      if (productId == null) {
        return PaymentResult.failure('缺少产品ID参数');
      }

      // 查询产品详情
      const Set<String> productIds = <String>{'product_id_here'}; // 替换为实际的产品ID
      final ProductDetailsResponse response =
          await _inAppPurchase.queryProductDetails(productIds);

      if (response.notFoundIDs.isNotEmpty) {
        return PaymentResult.failure('未找到产品信息: ${response.notFoundIDs}');
      }

      if (response.productDetails.isEmpty) {
        return PaymentResult.failure('产品详情为空');
      }

      final productDetails = response.productDetails.first;

      // 创建购买参数
      final PurchaseParam purchaseParam = PurchaseParam(
        productDetails: productDetails,
      );

      // 发起购买
      final bool success =
          await _inAppPurchase.buyNonConsumable(purchaseParam: purchaseParam);

      if (success) {
        return PaymentResult.success(
          transactionId: 'android_iap_${DateTime.now().millisecondsSinceEpoch}',
          data: {
            'method': 'android_in_app_purchase',
            'product_id': productId,
          },
        );
      } else {
        return PaymentResult.failure('发起Google Play内购失败');
      }
    } catch (e) {
      return PaymentResult.failure('Android内购失败: ${e.toString()}');
    }
  }

  /// 检查微信是否安装
  Future<bool> _isWechatInstalled() async {
    try {
      final result = await _wechatPayChannel.invokeMethod('isWechatInstalled');
      return result == true;
    } catch (e) {
      print('检查微信安装状态失败: $e');
      return false;
    }
  }

  /// 处理微信支付原生回调
  Future<dynamic> _handleWechatPayNativeCall(MethodCall call) async {
    switch (call.method) {
      case 'onPayResult':
        // 处理微信支付结果
        final Map<dynamic, dynamic> result = call.arguments;
        print('微信支付回调结果: $result');
        // 这里可以通过事件总线或回调函数通知UI层
        break;
      default:
        throw PlatformException(
          code: 'Unimplemented',
          details: 'android_payment_handler未实现方法: ${call.method}',
        );
    }
  }

  /// 检查支付宝可用性
  Future<bool> isAlipayAvailable() async {
    if (!Platform.isAndroid) return false;

    try {
      await initialize();
      return await _alipayChannel.invokeMethod('isAlipayInstalled') == true;
    } catch (e) {
      print('检查支付宝可用性失败: $e');
      return false;
    }
  }

  /// 检查微信支付可用性
  Future<bool> isWechatPayAvailable() async {
    if (!Platform.isAndroid) return false;

    try {
      await initialize();
      return await _isWechatInstalled();
    } catch (e) {
      print('检查微信支付可用性失败: $e');
      return false;
    }
  }

  /// 检查Google Play内购可用性
  Future<bool> isInAppPurchaseAvailable() async {
    if (!Platform.isAndroid) return false;

    try {
      await initialize();
      return _isInAppPurchaseAvailable;
    } catch (e) {
      print('检查Android内购可用性失败: $e');
      return false;
    }
  }

  /// 获取支付环境状态
  Future<Map<String, bool>> getPaymentEnvironmentStatus() async {
    if (!Platform.isAndroid) return {};

    final status = <String, bool>{};

    try {
      await initialize();

      status['alipay_available'] = await isAlipayAvailable();
      status['wechat_pay_available'] = await isWechatPayAvailable();
      status['in_app_purchase_available'] = await isInAppPurchaseAvailable();
    } catch (e) {
      print('获取Android支付环境状态失败: $e');
    }

    return status;
  }

  /// 清理资源
  void dispose() {
    _isInitialized = false;
    // 这里可以取消监听器等
  }
}
