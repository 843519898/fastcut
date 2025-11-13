import 'package:flutter/material.dart';
import 'package:flutter_module/utils/tool/resolve_cdn.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_module/pages/vip/components/benefits.dart';
import 'package:flutter_module/pages/vip/components/benefits_contrast.dart';
import 'package:flutter_module/pages/vip/components/agreement_protocol.dart';
import 'package:flutter_module/pages/vip/components/agreement_sheet.dart';
import 'package:flutter_module/pages/vip/vip_plan.dart';
import 'package:flutter_module/routes/route_name.dart';
import 'package:flutter_module/pages/vip/components/vip_item.dart';
import 'package:flutter_module/pages/vip/vip_logic_mixin.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:flutter_module/components/cx-components-ui/cx-pay/select-pay-popup.dart';
import 'package:provider/provider.dart';
import '../../services/vip.dart';
import 'package:intl/intl.dart';
import 'dart:io';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:flutter/services.dart';
import '../../utils/tool/cx_tools.dart';
import '../../services/common_service.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter_store_kit/flutter_store_kit.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:flutter_module/utils/apple_pay.dart';
import 'package:flutter_module/routes/routes_change.dart';
import 'package:flutter_module/utils/track_event.dart';
import 'package:flutter_module/utils/event_bus.dart';
import 'package:flutter_module/config/app_env.dart';

class VipPage extends StatefulWidget {
  final VoidCallback? onClose;  // 添加回调函数
  final String? fromNative; // 添加fromNative参数
  const VipPage({
    super.key,
    this.onClose,
    this.fromNative = '0',
  });

  @override
  State<VipPage> createState() => VipPageState();
}

class VipPageState extends State<VipPage> with VipLogicMixin, RouteChangeMixin {
  int _activeIndex = 0;
  bool _isAgree = false;
  // UserProvider? _userProvider; // 改为可空类型
  bool _isInitialized = false; // 添加初始化标志
  final _debouncer = CxDebouncer(milliseconds: 200); // 2秒防抖
  Map chandouInfo = {
    'total': 0
  };
  Map _userVip = {};
  Map _vipGoods = {};
  Map _userInfo = {
    'avatar': '',
    'nickname': '',
  };
  final InAppPurchase _iap = InAppPurchase.instance;
  // late StreamSubscription<List<PurchaseDetails>> _subscription;
  bool isLoading = false;
  // Map IosPayOrder = {};
  bool showInviationPort = false;

  @override
  void initState() {
    super.initState();
    // 在下一帧渲染完成后初始化UserProvider
    WidgetsBinding.instance.addPostFrameCallback((_) {
      setState(() {
        // _userProvider = Provider.of<UserProvider>(context, listen: false);
        _isInitialized = true;
      });
    });
    ApplePay.init();
    _getResetPage();
    // _subscription = _iap.purchaseStream.listen(_handlePurchaseUpdate);
    // _getResetPage();
    // _initSquarePayment();
    // StoreKit.instance.addErrorListener(_onError);
  }

  // @override
  // void didChangeDependencies() {
  //   super.didChangeDependencies();
  // }

  @override
  void dispose() {
    // _subscription?.cancel();
    _debouncer.dispose();
    super.dispose();
  }

  @override
  void onRoutePopNext() {
    // 当从其他页面返回到当前页面时刷新数据
    _getChanDou();
  }

  void _getResetPage() {
    _getUserInfo();
    _getVipGoods();
    _getChanDou();
    _getVipInfo();
    _getShareCode();
  }

  void _getChanDou() async{
    final res = await getUserChanDou();
    setState(() {
      chandouInfo = res as Map;
    });
  }

  _getVipInfo() async {
    print('getUserVip接口被调用了');
    final res = await getUserVip();
    setState(() {
      _userVip = res as Map;
    });
  }

  _getVipGoods() async {
    try {
      final res = await getPromotionsMe();
      res as Map;
      final vip = await getTradeGoods({
        'type': 'VIP_GOODS'
      });
      setState(() {
        final list = vip as List;
        if (res['data']['invitee_unique_id'].toString().isNotEmpty) {
          _vipGoods = Map.from(list[0]);
          if (_vipGoods['skus'] != null && _vipGoods['skus'] is List && _vipGoods['skus'].isNotEmpty) {
            _vipGoods['skus'] = List.from(_vipGoods['skus'])..removeAt(0);
          }
        } else {
          _vipGoods = list[0];
        }
      });

    } catch (e) {
      print('获取VIP商品信息失败: $e');
    }
  }

  void _getUserInfo() async {
    final res = await getUserInfo();
    setState(() {
      res as Map;
      _userInfo = res['data'];
    });
  }

  String _getButtonPrice() {
    if (!_vipGoods.containsKey('skus') || _vipGoods['skus'].isEmpty) {
      return '';
    }
    return _vipGoods['skus'][_activeIndex]?['price'].toString() ?? '';
  }

  String _getUserVipDesc() {
    if (!_userVip.containsKey('vip_version_info')) {
      return '';
    }
    if (_userVip['free']) {
      return '暂未开通会员';
    } else {
      return '有效期至 ${DateFormat('yyyy-MM-dd').format(
        DateTime.fromMillisecondsSinceEpoch(
          int.parse(_userVip['vip_version_info']['expire_at'].toString()),
        ),
      )}';
    }
  }

  void _handleVipTap() async {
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

  _onOpenVipTap() {
    _debouncer.run(() {
      TrackEvent.report('VipCenter', 'Click', 'Pay', { 'content': _activeIndex == 0 ? '月会员' : '年度会员' }, '{}');
      _handleVipTap();
    });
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
        await ApplePay.pay(_vipGoods['skus'][_activeIndex]['extend_product_id'], _vipGoods['id'], _vipGoods['skus'][_activeIndex]['id'], () {
          print('刷新');
          _getResetPage();
        });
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

    SelectPayPopup.show(context, _vipGoods['skus'][_activeIndex], _vipGoods, onClose: () {}, onOk: () {
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
      EventBus().emit('updateVipApi', {});

      _getResetPage();
    });
  }

  void _getShareCode() async {
    final res = await getPromotionsMe();
    res as Map;
    if (res['data']['promoter_code'].toString().isNotEmpty) {
      setState(() {
        showInviationPort = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // 这个属性对于让内容延伸到状态栏区域很重要
      extendBodyBehindAppBar: true,
      // 使用透明AppBar，高度为0
      body: contextWidget(),
    );
  }

  _onBack() {
    if (Platform.isIOS && widget.fromNative == '1') {
      // NativeBridge.closeModalBottomSheet('buyVipSheet', context, true);
    } else {
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      } else {
        SystemNavigator.pop();
      }
    }
  }

  Widget topBar() {
    return Container(
      margin: EdgeInsets.only(left: 0, right: 12.w),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: Icon(Icons.arrow_back_ios_new_rounded),
            iconSize: 24.w,
            onPressed: _onBack,
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pushNamed(RouteName.orderRecord);
            },
            style: TextButton.styleFrom(padding: EdgeInsets.all(0)),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  '订单记录',
                  style: TextStyle(
                    color: Color(0xFF111111),
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                SizedBox(width: 4.w),
                Image.network(
                  resolveCDN('@cdn?f3e5798a1f85'),
                  width: 24.w,
                  height: 24.w,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget chandou() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      spacing: 2.w,
      children: [
        Image.network(
          resolveCDN('@cdn?21ab12320dfa'),
          width: 14.w,
          height: 14.h,
        ),
        Text(
          chandouInfo['total'].toString() ?? '0',
          textAlign: TextAlign.center,
          style: TextStyle(
            height: 1.2,
            color: Colors.black,
            fontWeight: FontWeight.w600,
            fontSize: 16.sp,
          ),
        ),
        if (_userVip.containsKey('free') && !_userVip['free'])
        TextButton(
          onPressed: () {
            TrackEvent.report('VipCenter', 'Click', 'BeanCenter', '', '{}');
            Navigator.of(context).pushNamed(RouteName.chandouCenter);
          },
          style: TextButton.styleFrom(
            padding: EdgeInsets.only(
              left: 4.w,
              right: 2.w,
              top: 4.w,
              bottom: 2.w,
            ),
            minimumSize: Size(0, 0),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text(
                '充值',
                textAlign: TextAlign.center,
                style: TextStyle(
                  height: 1,
                  color: Color(0xFF86909C),
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w400,
                ),
              ),
              Image.network(
                resolveCDN('@cdn?65c49604822e'),
                width: 14.w,
                height: 14.w,
              ),
            ],
          ),
        ),
        SizedBox(width: 2.w),
      ],
    );
  }

  Widget userInfo() {
    // 使用初始化标志检查
    // if (!_isInitialized || _userProvider == null) {
    //   return Container(
    //     margin: EdgeInsets.only(left: 12.w, right: 12.w),
    //     width: double.infinity,
    //     height: 40.h,
    //     color: Colors.transparent,
    //   );
    // }

    // final userInfo = _userProvider!.userInfo;

    return Container(
      margin: EdgeInsets.only(left: 12.w, right: 12.w),
      width: double.infinity,
      color: Colors.transparent,
      child: Row(
        children: [
          if (_userInfo['avatar'] != '')
          Hero(
            tag: 'avatar',
            child: ClipRRect(
              //剪裁为圆角矩形
              borderRadius: BorderRadius.circular(40),
              child: Image.network(
                _userInfo['avatar'] ?? '',
                width: 40.w,
                height: 40.h,
              ),
            ),
          ),
          SizedBox(width: 8.w),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4.h,
            children: [
              Row(
                children: [
                  Text(
                    _userInfo['nickname'] ?? '',
                    style: TextStyle(
                      color: Color(0xFF333333),
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  SizedBox(width: 4.w),
                  if (_userVip.containsKey('free') && !_userVip['free'])
                    Image.network(resolveCDN('@cdn?608b9a1197ef'), width: 16.w, height: 16.h),
                ],
              ),
              Text(
                _getUserVipDesc() ?? '',
                style: TextStyle(
                  color: Color(0xFF999999),
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
          Expanded(child: SizedBox()),
          chandou(),
        ],
      ),
    );
  }

  Widget vipBox() {
    return Padding(
      padding: EdgeInsets.only(left: 12.w, right: 12.w),
      child: Row(
        spacing: 12.w,
        children:
        _vipGoods.containsKey('skus') && _vipGoods['skus'] != null
            ? (_vipGoods['skus'] as List).map((e) => VipItem(
            vipPlan: e,
            isActive: _activeIndex == _vipGoods['skus'].indexOf(e),
            onTap: () {
              setState(() {
                _activeIndex = _vipGoods['skus'].indexOf(e);
              });
            },
        ),
        )
            .toList()
            : [],
      ),
    );
  }

  Widget openVipButton() {
    return GestureDetector(
      onTap: _onOpenVipTap,
      child: Container(
        alignment: Alignment.center,
        width: double.infinity,
        height: 48.h,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(40.r),
          color: Color(0xFF1C1C1E)
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              _userVip['vip_version_info'] != null ? '立即续费' : '立即开通',
              style: TextStyle(
                color: Colors.white,
                fontSize: 14.sp,
                fontWeight: FontWeight.w500,
              ),
            ),
            SizedBox(width: 4.w,),
            Text(
              '¥${_getButtonPrice()}',
              style: TextStyle(
                color: Colors.white,
                fontSize: 14.sp,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        )
      ),
    );
  }

  Widget contextWidget() {
    return Container(
      color: Color(0xFFFFFFFF),
      child: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: Image.asset(
              'asset/images/home/背景.png',
              width: MediaQuery.of(context).size.width,
              fit: BoxFit.cover,
              height: 316.h,
            ),
          ),
          Column(
            children: [
              Container(
                width: double.infinity,
                margin: EdgeInsets.only(
                  top: MediaQuery.of(context).viewPadding.top,
                ),
                child: Column(
                  children: [
                    topBar(),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  child: Container(
                    // 添加底部边距，为固定按钮留出空间
                    padding: EdgeInsets.only(
                      bottom: 120.h + MediaQuery.of(context).viewPadding.bottom,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        userInfo(),
                        SizedBox(height: 16.h),
                        if (showInviationPort)
                        GestureDetector(
                          onTap: () async {
                            await Navigator.pushNamed(
                              context,
                              '/h5_route_page',
                              arguments: {'url': '${AppEnv.h5BaseUrl}/h5/kj/invitation'},
                            );
                          },
                          child: Image.network(resolveCDN('@cdn?a4811f92e936'), width: double.infinity, height: 80.h),
                        ),
                        if (showInviationPort)
                          SizedBox(height: 24.h),
                        vipBox(),
                        SizedBox(height: 24.h),
                        Container(
                          margin: EdgeInsets.only(left: 12.w, right: 12.w),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '会员权益',
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF111111),
                                ),
                              ),
                              SizedBox(height: 12.h),
                              Benefits(),
                            ],
                          ),
                        ),
                        SizedBox(height: 24.h),
                        Container(
                          margin: EdgeInsets.only(left: 12.w, bottom: 12.w),
                          child: Text(
                            '权益对比',
                            style: TextStyle(
                              fontSize: 12.sp,
                              fontWeight: FontWeight.w400,
                              color: Color(0xFF111111),
                            ),
                          ),
                        ),
                        Container(
                          width: double.infinity,
                          margin: EdgeInsets.only(left: 12.w, right: 12.w),
                          child: BenefitsContrast(),
                        ),
                        SizedBox(height: 16.h),
                        Padding(
                          padding: EdgeInsets.only(left: 12.w, right: 12.w),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('会员服务说明', style: TextStyle(color: Colors.black, fontSize: 14.sp, fontWeight: FontWeight.w500)),
                              SizedBox(height: 8.h),
                              Text('1.会员属于虚拟商品，开通后不可退换。', style: TextStyle(color: Color(0xFF8E8E93), fontSize: 12.sp)),
                              SizedBox(height: 2.h),
                              Text('2.未满18岁未成年应在监护人的监护指导下进行付费操作。', style: TextStyle(color: Color(0xFF8E8E93), fontSize: 12.sp)),
                            ],
                          ),
                        ),
                        SizedBox(height: 12.h),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          // 将底部SafeArea固定在Stack底部，避免被苹果支付弹窗影响
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              color: Color(0xFFFFFFFF), // 添加白色背景
              child: SafeArea(
                top: false,
                bottom: true,
                child: Container(
                  padding: EdgeInsets.only(left: 12.w, right: 12.w, top: 12.h),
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
            ),
          ),
          if (isLoading)
            ModalBarrier(dismissible: false, color: Colors.black.withOpacity(0.5)),
          if (isLoading)
            Center(
              child: SpinKitFadingCircle(
                color: Colors.white,
                size: 50.0,
              ),
            ),
        ],
      ),
    );
  }
}
