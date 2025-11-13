import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_store_kit/flutter_store_kit.dart';
import 'package:pay/pay.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../../services/vip.dart';
import 'payment_manager.dart';

/// iOS平台支付处理器
///
/// 严格遵循Apple Store规则：
/// - 仅支持Apple Pay和App内购买
/// - 禁止任何第三方支付方式
class IOSPaymentHandler {
  static IOSPaymentHandler? _instance;

  IOSPaymentHandler._internal();

  static IOSPaymentHandler get instance {
    _instance ??= IOSPaymentHandler._internal();
    return _instance!;
  }

  // 内购产品SKU列表
  static const List<String> _iapSkus = [
    'com.chankuaijian.onemonthvip',
    'com.chankuaijian.oneyearvip',
    'com.chankuaijian.chanbean600',
    'com.chankuaijian.chanbean1200',
    'com.chankuaijian.chanbean2400',
    'com.chankuaijian.chanbean4800'
  ];

  // Apple Pay配置JSON字符串
  static const String _applePayConfig = '''
{
  "provider": "apple_pay",
  "data": {
    "merchantIdentifier": "merchant.com.chankuaijian.fastcut",
    "displayName": "快剪",
    "merchantCapabilities": ["3DS", "debit", "credit"],
    "supportedNetworks": ["amex", "visa", "discover", "masterCard"],
    "countryCode": "US",
    "currencyCode": "USD",
    "requiredBillingContactFields": ["emailAddress", "name"],
    "requiredShippingContactFields": [],
    "shippingMethods": []
  }
}
''';

  Map _currentOrder = {};
  bool _isInitialized = false;
  Pay? _payClient;

  /// 初始化iOS支付环境
  Future<void> initialize() async {
    if (!Platform.isIOS) {
      throw UnsupportedError('IOSPaymentHandler只能在iOS平台使用');
    }

    if (_isInitialized) return;

    try {
      // 初始化内购
      await StoreKit.instance.initialize(_iapSkus);

      // 初始化Apple Pay
      final paymentConfig =
          PaymentConfiguration.fromJsonString(_applePayConfig);
      _payClient = Pay({PayProvider.apple_pay: paymentConfig});

      _isInitialized = true;

      print('iOS支付环境初始化成功');
    } catch (e) {
      print('iOS支付环境初始化失败: $e');
      throw Exception('iOS支付环境初始化失败: $e');
    }
  }

  /// Apple Pay支付
  Future<PaymentResult> processApplePay(PaymentParams params) async {
    if (!Platform.isIOS) {
      return PaymentResult.failure('Apple Pay仅在iOS平台可用');
    }

    try {
      await initialize();

      if (_payClient == null) {
        return PaymentResult.failure('Apple Pay客户端未初始化');
      }

      // 检查Apple Pay可用性
      final isApplePayAvailable =
          await _payClient!.userCanPay(PayProvider.apple_pay);

      if (!isApplePayAvailable) {
        return PaymentResult.failure('当前设备不支持Apple Pay或未设置支付方式');
      }

      // 创建支付请求
      final paymentItems = [
        PaymentItem(
          label: params.title,
          amount: params.amount.toString(),
          status: PaymentItemStatus.final_price,
        ),
      ];

      // 发起Apple Pay支付
      final result = await _payClient!.showPaymentSelector(
        PayProvider.apple_pay,
        paymentItems,
      );

      // 处理支付结果
      if (result.isNotEmpty) {
        // 向服务器验证支付结果
        final verifyResult = await _verifyApplePayment(result, params.orderId);

        if (verifyResult) {
          return PaymentResult.success(
            transactionId: 'apple_pay_${DateTime.now().millisecondsSinceEpoch}',
            data: {
              'method': 'apple_pay',
              'payment_data': result,
            },
          );
        } else {
          return PaymentResult.failure('Apple Pay支付验证失败');
        }
      } else {
        return PaymentResult.failure('Apple Pay支付被取消');
      }
    } catch (e) {
      return PaymentResult.failure('Apple Pay支付失败: ${e.toString()}');
    }
  }

  /// iOS内购支付
  Future<PaymentResult> processInAppPurchase(PaymentParams params) async {
    if (!Platform.isIOS) {
      return PaymentResult.failure('iOS内购仅在iOS平台可用');
    }

    try {
      await initialize();

      // 从参数中获取产品ID和相关信息
      final productId = params.extra?['apple_product_id'] as String?;
      final goodsId = params.extra?['goods_id'];
      final skuId = params.extra?['sku_id'];

      if (productId == null || goodsId == null || skuId == null) {
        return PaymentResult.failure('缺少必要的内购参数');
      }

      // 检查产品ID是否在允许列表中
      if (!_iapSkus.contains(productId)) {
        return PaymentResult.failure('无效的产品ID: $productId');
      }

      // 创建订单
      final orderResponse = await getTradeOrders({
        'goods_id': goodsId,
        'sku_id': skuId,
        'quantity': 1,
      });
      _currentOrder = orderResponse as Map;

      // 设置购买监听器
      StoreKit.instance.addProStatusChangedListener((PurchasedItem item) {
        _onPurchaseStatusChanged(item, params);
      });

      // 发起内购
      final productIndex = _iapSkus.indexOf(productId);
      await _requestPurchase(productIndex);

      // 注意：这里不能直接返回结果，因为内购是异步的
      // 实际结果会通过监听器处理
      return PaymentResult.success(
        transactionId:
            'ios_iap_pending_${DateTime.now().millisecondsSinceEpoch}',
        data: {
          'method': 'ios_in_app_purchase',
          'status': 'pending',
        },
      );
    } catch (e) {
      return PaymentResult.failure('iOS内购失败: ${e.toString()}');
    }
  }

  /// 发起购买请求
  Future<void> _requestPurchase(int productIndex) async {
    try {
      final products = await StoreKit.instance.subscriptionItems;
      if (products.isEmpty) {
        Fluttertoast.showToast(
          msg: "未找到商品信息，请检查商品ID配置",
          toastLength: Toast.LENGTH_LONG,
          gravity: ToastGravity.CENTER,
        );
        return;
      }

      if (productIndex >= products.length) {
        throw Exception('产品索引超出范围: $productIndex');
      }

      // 发起订阅购买
      await StoreKit.instance.purchaseSubscription(products[productIndex]);
    } catch (e) {
      print('购买请求错误: $e');
      throw e;
    }
  }

  /// 处理购买状态变化
  Future<void> _onPurchaseStatusChanged(
      PurchasedItem item, PaymentParams params) async {
    try {
      // 向服务器验证收据
      await setTradeReceipt({
        'receipt': item.transactionReceipt.toString(),
        'business_trade_no': _currentOrder['order_no']
      });

      Fluttertoast.showToast(
        msg: "购买成功",
        toastLength: Toast.LENGTH_LONG,
        gravity: ToastGravity.CENTER,
      );

      // 这里可以触发回调通知上层购买成功
      print('iOS内购支付成功: ${item.transactionReceipt}');
    } catch (e) {
      print('iOS内购验证失败: $e');
      Fluttertoast.showToast(
        msg: "购买验证失败: ${e.toString()}",
        toastLength: Toast.LENGTH_LONG,
        gravity: ToastGravity.CENTER,
      );
    }
  }

  /// 验证Apple Pay支付
  Future<bool> _verifyApplePayment(
      Map<String, dynamic> paymentData, String orderId) async {
    try {
      // 这里实现Apple Pay的服务器验证逻辑
      // TODO: 调用服务器API验证Apple Pay支付结果

      print('验证Apple Pay支付: $paymentData');
      return true; // 临时返回true，实际需要服务器验证
    } catch (e) {
      print('Apple Pay验证失败: $e');
      return false;
    }
  }

  /// 检查Apple Pay可用性
  Future<bool> isApplePayAvailable() async {
    if (!Platform.isIOS) return false;

    try {
      await initialize();
      if (_payClient == null) return false;

      return await _payClient!.userCanPay(PayProvider.apple_pay);
    } catch (e) {
      print('检查Apple Pay可用性失败: $e');
      return false;
    }
  }

  /// 检查内购可用性
  Future<bool> isInAppPurchaseAvailable() async {
    if (!Platform.isIOS) return false;

    try {
      await initialize();
      final products = await StoreKit.instance.subscriptionItems;
      return products.isNotEmpty;
    } catch (e) {
      print('检查iOS内购可用性失败: $e');
      return false;
    }
  }

  /// 获取内购产品列表
  Future<List<dynamic>> getInAppPurchaseProducts() async {
    if (!Platform.isIOS) return [];

    try {
      await initialize();
      return await StoreKit.instance.subscriptionItems;
    } catch (e) {
      print('获取内购产品列表失败: $e');
      return [];
    }
  }

  /// 清理资源
  void dispose() {
    _currentOrder.clear();
    _isInitialized = false;
    _payClient = null;
  }
}
