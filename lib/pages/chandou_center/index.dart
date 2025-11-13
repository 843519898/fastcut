import 'package:flutter/material.dart';
import 'package:flutter_module/pages/vip/components/agreement_protocol.dart';
import 'package:flutter_module/pages/vip/components/agreement_sheet.dart';
import 'package:flutter_module/utils/tool/resolve_cdn.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'components/my_chandou.dart';
import 'package:flutter_module/routes/route_name.dart';
import 'chandou_plan.dart';
import '../../services/vip.dart';
import 'package:flutter_module/components/cx-components-ui/cx-pay/select-pay-popup.dart';
import '../../utils/tool/cx_tools.dart';
import 'dart:io' show Platform;
import 'package:flutter/services.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart'; // 如果你想要使用SpinKit加载器
import 'package:flutter_module/utils/apple_pay.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:flutter_module/utils/track_event.dart';
import 'package:flutter_module/utils/event_bus.dart';

class ChandouCenter extends StatefulWidget {
  final dynamic params;

  const ChandouCenter({super.key, this.params});

  @override
  State<ChandouCenter> createState() => _ChandouCenterState();
}

class _ChandouCenterState extends State<ChandouCenter> {
  int _activeIndex = 0;
  bool _isAgree = false;
  Map chandouInfo = {'total': 0, 'vip': 0, 'single': 0, 'gift': 0};
  bool isLoading = false;

  Map beansGoods = {};
  final _debouncer = CxDebouncer(milliseconds: 500); // 2秒防抖
  List _chandouList = [];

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

  void _onResetPage() {
    _getChanDou();
  }

  _getVipGoods() async {
    try {
      final res = await getTradeGoods({'type': 'BENEFIT_GOODS'});
      final list = res as List;
      if (list.isNotEmpty) {
        // String price = list[0]['skus'][0]['price'];
        // double pr = double.parse(price);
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
        // StoreKit.instance.initialize([]);
        // StoreKit.instance.addProStatusChangedListener(_onProStatusChanged);
        // final res = await getTradeOrders({
        //   'goods_id': _vipGoods['id'],
        //   'sku_id': _vipGoods['skus'][_activeIndex]['id'],
        //   'quantity': 1,
        // });
        // setState(() {
        //   IosPayOrder = res as Map;
        // });
        // 使用单独的方法处理购买请求
        // await _requestPurchase();
      } catch (e) {
        print('购买过程发生错误: $e');
        Fluttertoast.showToast(
          msg: "购买过程出错：${e.toString()}",
          toastLength: Toast.LENGTH_LONG,
          gravity: ToastGravity.CENTER,
        );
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
    return Scaffold(
        backgroundColor: Color(0xFFffffff),
        appBar: AppBar(
          scrolledUnderElevation: 0.0,
          leading: IconButton(
            onPressed: () {
              Navigator.of(context).pop();
            },
            icon: Icon(Icons.arrow_back_ios_new_rounded),
          ),
          backgroundColor: Color(0xFFffffff),
          centerTitle: true,
          title: Text(
            '蝉豆中心',
            style: TextStyle(
              color: Color(0xFF111111),
              fontSize: 18.sp,
              fontWeight: FontWeight.w500,
            ),
          ),
          actions: [
            TextButton(
                onPressed: () {
                  Navigator.of(context).pushNamed(RouteName.chandouList);
                },
                child: Row(
                  children: [
                    Image.network(resolveCDN('@cdn?ccf2227ebdf4'),
                        width: 14.w, height: 14.h),
                    SizedBox(width: 4.w),
                    Text(
                      '明细',
                      style:
                          TextStyle(color: Color(0xFF111111), fontSize: 14.sp),
                    ),
                  ],
                )),
          ],
        ),
        body: Stack(
          children: [
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 12.h),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(height: 12.h),
                  MyChandou(chandouInfo: chandouInfo),
                  SizedBox(height: 24.h),
                  Text(
                    '请选择充值额度',
                    style: TextStyle(
                      color: Color(0xFF111111),
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  SizedBox(height: 12.h),
                  _buildChandouList(),
                  SizedBox(height: 12.h),
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.vertical,
                      child: Container(
                          width: double.infinity, child: _noticeBox()),
                    ),
                  ),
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
                            fromNative: '1',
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
          TrackEvent.report('BeanCenter', 'Click', 'Pay', { 'content': _chandouList[_activeIndex]['code'] }, '{}');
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
          ),
        ),
      ),
    );
  }

  Widget _noticeBox() {
    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: Color(0xFFF7F8FA),
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '蝉豆充值须知',
            style: TextStyle(color: Color(0xFF111111), fontSize: 12.sp),
          ),
          SizedBox(height: 8.h),
          Text(
            '1. 蝉豆暂不支持转赠、提现和兑换现金',
            style: TextStyle(color: Color(0xFF86909C), fontSize: 12.sp),
          ),
          SizedBox(height: 2.h),
          Text(
            '2. 蝉豆充值成功后，不支持无理由退款',
            style: TextStyle(color: Color(0xFF86909C), fontSize: 12.sp),
          ),
          SizedBox(height: 2.h),
          Text(
            '3. 充值过程中如遇问题，可联系右下角客服处理',
            style: TextStyle(color: Color(0xFF86909C), fontSize: 12.sp),
          ),
        ],
      ),
    );
  }

  Widget itemChandou({
    required chandouPlan,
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
          color: isActive ? Color.fromRGBO(0, 122, 255, 0.1) : Colors.white,
          borderRadius: BorderRadius.circular(12.r),
          border: isActive
              ? Border.all(color: Color(0xFF007AFF), width: 1.5.w)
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
                  ),
                ),
              ],
            ),
            SizedBox(height: 4.h),
            Text(
              "￥${chandouPlan['price']}",
              style: TextStyle(color: Color(0xFF4E5969), fontSize: 12.sp),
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
