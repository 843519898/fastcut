import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_module/pages/vip/components/agreement_protocol.dart';
import 'package:flutter_module/pages/vip/components/agreement_sheet.dart';
import 'package:flutter_module/utils/tool/resolve_cdn.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'chandou_plan.dart';
import 'components/my_chandou.dart';
import '../../services/vip.dart';
import 'package:flutter_module/components/cx-components-ui/cx-pay/select-pay-popup.dart';
import 'package:flutter_module/utils/native_bridge.dart';
import 'package:flutter/services.dart';
import '../../utils/tool/cx_tools.dart';
import '../../services/common_service.dart'; // 接口
import 'dart:io' show Platform;
import 'package:flutter_spinkit/flutter_spinkit.dart'; // 如果你想要使用SpinKit加载器
import 'package:flutter_module/utils/apple_pay.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:flutter_module/utils/track_event.dart';
import 'package:flutter_module/utils/event_bus.dart';

class BuyChandouSheet extends StatefulWidget {
  final String? fromNative; // 添加fromNative参数

  const BuyChandouSheet({super.key, this.fromNative = '0'});

  static Future<void> show(
    BuildContext context, {
    required Function() onClose,
    required Function() onOk,
  }) async {
    print('BuyChandouSheet start');
    final String? currentRoute = getCurrentTopRoute(context);
    TrackEvent.report('PayPopup', 'View', '', { 'page': currentRoute, 'benefit': '蝉豆' }, '{}');
    try {
      await showModalBottomSheet(
        context: context,
        backgroundColor: Colors.transparent,
        isDismissible: true,
        enableDrag: true,
        isScrollControlled: true,
        constraints: BoxConstraints(maxHeight: 613.h),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
        ),
        builder: (BuildContext context) {
          print('Building bottom sheet');
          return BuyChandouSheet();
        },
      ).then((_) {
        print('弹窗执行成功');
        onClose();
      }).catchError((error) {
        print('Show bottom sheet error: $error');
        onClose();
      });
    } catch (e) {
      print('Show method error: $e');
      onClose();
    }
  }

  @override
  State<BuyChandouSheet> createState() => _BuyChandouSheetState();
}

class _BuyChandouSheetState extends State<BuyChandouSheet> {
  int _activeIndex = 0;
  bool _isAgree = false;
  Map chandouInfo = {
    'total': 0,
    'vip': 0,
    'single': 0,
  };
  final _debouncer = CxDebouncer(milliseconds: 500); // 2秒防抖
  List _chandouList = [];
  Map beansGoods = {};
  bool isLoading = false;

  @override
  void initState() {
    super.initState();
    _getChanDou();
    _getVipGoods();
    ApplePay.init();
  }

  @override
  void dispose() {
    _debouncer.dispose();
    super.dispose();
  }

  void _getChanDou() async {
    final res = await getUserChanDou();
    setState(() {
      chandouInfo = res as Map;
    });
  }

  _getVipGoods() async {
    try {
      final res = await getTradeGoods({'type': 'BENEFIT_GOODS'});
      final list = res as List;
      if (list.isNotEmpty) {
        List chandouSkus = list[0]['skus'] ?? [];
        // 按价格从小到大排序
        chandouSkus.sort((a, b) {
          double priceA = double.tryParse(a['price'].toString()) ?? 0.0;
          double priceB = double.tryParse(b['price'].toString()) ?? 0.0;
          return priceA.compareTo(priceB);
        });
        setState(() {
          beansGoods = list[0];
          _chandouList = chandouSkus;
        });
      }
    } catch (e) {
      print('获取VIP商品信息失败: $e');
    }
  }

  void _onResetPage() {
    _getChanDou();
  }

  void _onPay() async {
    if (Platform.isIOS) {
      try {
        setState(() {
          isLoading = true;
        });
        Future.delayed(Duration(seconds: 3), () {
          setState(() {
            isLoading = false;
          });
        });
        await ApplePay.pay(_chandouPlan['extend_product_id'], beansGoods['id'],
            _chandouPlan['id'], () {
          _onResetPage();
        });
      } catch (e) {
        setState(() {
          isLoading = false;
        });
      }
      return;
    }
    SelectPayPopup.show(
        context,
        {
          'id': _chandouPlan['id'],
          'price': _chandouPlan['price'],
          'quantity': _chandouPlan['code']
        },
        {'id': beansGoods['id']},
        onClose: () {}, onOk: () {
      print('支付成功的毁掉；');
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      } else {
        // SystemNavigator.pop();
      }
      EventBus().emit('updateVipApi', {});
      _onResetPage();
    });
  }

  _onOpenVipTap() {
    if (!_isAgree) {
      AgreementSheet.show(
        context,
        onClose: () {
          Navigator.of(context).pop();
        },
        onOk: () {
          setState(() {
            _isAgree = true;
          });
          Navigator.of(context).pop();
          _onPay();
        },
      );
    } else {
      _onPay();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(16.r),
          topRight: Radius.circular(16.r),
        ),
        child: Stack(
          children: [
            Container(
              padding: EdgeInsets.only(left: 12.w, right: 12.w),
              color: Colors.white,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 60.h,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Positioned(
                          top: 0,
                          right: 0,
                          child: TextButton(
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.only(
                                left: 4.w,
                                right: 0,
                                top: 4.w,
                                bottom: 2.w,
                              ),
                              minimumSize: Size(0, 0),
                            ),
                            onPressed: () {
                              Navigator.of(context).pop();
                            },
                            child: Image.network(
                              resolveCDN('@cdn?66bb0123493c'),
                              width: 24.w,
                              height: 24.h,
                            ),
                          ),
                        ),
                        Text(
                          '蝉豆余额不足',
                          style: TextStyle(
                            color: Color(0xFF111111),
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w500,
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ],
                    ),
                  ),
                  MyChandou(chandouInfo: chandouInfo),
                  SizedBox(height: 12.h),
                  Text(
                    '请选择充值额度',
                    style: TextStyle(
                      color: Color(0xFF111111),
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w600,
                      decoration: TextDecoration.none,
                    ),
                  ),
                  SizedBox(height: 12.h),
                  _buildChandouList(),
                  SizedBox(height: 12.h),
                  SafeArea(
                    bottom: true, // 仅设置底部安全距离
                    child: Container(
                      child: Column(
                        children: [
                          openVipButton(),
                          AgreementProtocol(
                            defaultChecked: _isAgree,
                            onCheckChange: (value) {
                              setState(() {
                                _isAgree = value;
                              });
                            },
                            onClose: () {},
                            fromNative: widget.fromNative,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (isLoading)
              ModalBarrier(
                  dismissible: false,
                  color: Colors.black.withOpacity(0.5)), // 创建全屏遮罩
            if (isLoading)
              Center(
                // 将加载指示器置于中心
                child: SpinKitFadingCircle(
                  // 使用SpinKit加载器，或者任何其他你喜欢的加载指示器
                  color: Colors.white,
                  size: 50.0,
                ),
              ),
          ],
        ));
  }

  get _chandouPlan {
    if (_chandouList.isNotEmpty) {
      return _chandouList[_activeIndex];
    }
    return {'price': '0', 'code': '0'};
  }

  Widget openVipButton() {
    return GestureDetector(
      onTap: () {
        _debouncer.run(() {
          final String? currentRoute = getCurrentTopRoute(context);
          TrackEvent.report('PayPopup', 'View', 'Pay', { 'page': currentRoute, 'benefit': '蝉豆', 'content': _chandouList[_activeIndex]['code'] }, '{}');
          _onOpenVipTap();
        });
      },
      child: Container(
        alignment: Alignment.center,
        width: double.infinity,
        height: 44.h,
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(40.r),
            color: Color(0xFF1C1C1E)),
        child: Text(
          '立即购买 ¥${_chandouPlan['price']}',
          style: TextStyle(
            color: Colors.white,
            fontSize: 14.sp,
            fontWeight: FontWeight.w500,
            decoration: TextDecoration.none,
          ),
        ),
      ),
    );
  }

  Widget itemChandou({
    required Map chandouPlan,
    required int index,
    bool isActive = false,
  }) {
    return GestureDetector(
      onTap: () {
        setState(() {
          _activeIndex = index;
        });
      },
      child: Container(
        width: 111.w,
        height: 78.h,
        decoration: BoxDecoration(
          color: isActive ? Color(0x33A1F74A) : Colors.white,
          borderRadius: BorderRadius.circular(12.r),
          border: isActive
              ? Border.all(color: Color(0xFFA1F74A), width: 1.5.w)
              : Border.all(color: Color(0xFFF2F3F5), width: 1.5.w),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Image.network(
                  resolveCDN('@cdn?bcc43b47a5cf'),
                  width: 14.w,
                  height: 14.h,
                ),
                SizedBox(width: 2.w),
                Text(
                  chandouPlan['code'],
                  style: TextStyle(
                    color: Color(0xFF111111),
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w600,
                    decoration: TextDecoration.none,
                  ),
                ),
              ],
            ),
            SizedBox(height: 4.h),
            Text(
              "￥${chandouPlan['price']}",
              style: TextStyle(
                  color: Color(0xFF4E5969),
                  fontSize: 12.sp,
                  decoration: TextDecoration.none),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChandouList() {
    return Container(
      child: Wrap(
        spacing: 8.w,
        runSpacing: 8.h,
        children: _chandouList
            .map(
              (e) => itemChandou(
                chandouPlan: e,
                index: _chandouList.indexOf(e),
                isActive: _activeIndex == _chandouList.indexOf(e),
              ),
            )
            .toList(),
      ),
    );
  }
}
