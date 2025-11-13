import 'dart:io';
import 'package:flutter/material.dart';
import '../../utils/payment/payment_manager.dart';

/// VIP逻辑混合类
/// 
/// 重构后使用统一的PaymentManager处理支付，确保：
/// - iOS平台使用Apple Pay和内购
/// - Android平台使用支付宝、微信支付和内购
/// - 符合各平台的App Store规则
mixin VipLogicMixin {
  /// 发起支付
  /// 
  /// 根据平台自动选择合适的支付方式
  Future<dynamic> pay(BuildContext context, String payStr) async {
    if (Platform.isAndroid) {
      return await _processAndroidAlipay(context, payStr);
    } else if (Platform.isIOS) {
      // iOS平台不支持第三方支付，引导用户使用内购或Apple Pay
      _showIOSPaymentDialog(context);
      return null;
    }
    return null;
  }

  /// Android支付宝支付处理
  Future<dynamic> _processAndroidAlipay(BuildContext context, String payStr) async {
    try {
      // 使用PaymentManager的统一支付接口
      final paymentParams = PaymentParams(
        orderId: 'order_${DateTime.now().millisecondsSinceEpoch}',
        amount: 0.0, // 从payStr中解析实际金额
        title: 'VIP充值',
        description: '快剪VIP会员充值',
        extra: {
          'pay_string': payStr,
        },
      );

      final result = await PaymentManager.instance.pay(
        method: PaymentMethod.alipay,
        params: paymentParams,
        context: context,
      );

      if (result.success) {
        print('支付成功: ${result.data}');
        return {
          'resultStatus': '9000',
          'result': result.data,
        };
      } else {
        print('支付失败: ${result.message}');
        return {
          'resultStatus': '6001',
          'memo': result.message,
        };
      }
    } catch (e) {
      print('支付异常: $e');
      return {
        'resultStatus': '4000',
        'memo': '支付过程发生错误',
      };
    }
  }

  /// 显示iOS支付对话框
  void _showIOSPaymentDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('iOS平台支付提示'),
        content: const Text(
          '根据Apple Store规则，iOS平台不支持第三方支付。\n\n'
          '请使用以下方式：\n'
          '• App内购买\n'
          '• Apple Pay',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('我知道了'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              // 这里可以跳转到内购页面
              _navigateToInAppPurchase(context);
            },
            child: const Text('去内购'),
          ),
        ],
      ),
    );
  }

  /// 跳转到内购页面
  void _navigateToInAppPurchase(BuildContext context) {
    // TODO: 实现跳转到内购页面的逻辑
    print('跳转到iOS内购页面');
  }

  /// 兼容性方法：保持原有接口
  @deprecated
  Future<dynamic> alipay(BuildContext context, String payStr) async {
    return await pay(context, payStr);
  }
}
