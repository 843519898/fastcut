import 'package:flutter/material.dart';
import 'package:flutter_module/utils/tool/resolve_cdn.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import '../../provider/user_provider.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart'; // 添加导入
import '../../config/app_env.dart';
import '../../services/vip.dart';
import 'package:intl/intl.dart';
import 'package:flutter_phoenix/flutter_phoenix.dart';
import '../../utils/tool/cx_tools.dart';
import '../../pages/login/service/login_manager.dart';

import '../../routes/route_name.dart'; // 添加路由名称导入
import 'setting_page.dart';
import 'package:flutter_module/pages/web_view/h5_route_page.dart';
import '../../components/share/index.dart'; // 添加分享组件导入
import 'package:flutter_module/components/share/share_manager.dart';
import 'package:fluwx/fluwx.dart' as fluwx;
import 'package:flutter_module/utils/track_event.dart';
import 'package:flutter_module/utils/event_bus.dart';
import 'dart:async';

class Mine extends StatefulWidget {
  const Mine({super.key});

  @override
  State<Mine> createState() => _MineState();
}

class _MineState extends State<Mine> with WidgetsBindingObserver, AutomaticKeepAliveClientMixin {
  
  @override
  bool get wantKeepAlive => true;
  late UserProvider _userProvider; // 添加UserProvider
  Map<String, dynamic> _userVip = {};
  Map<String, dynamic> chandouInfo = {'total': 0};
  final _debouncer = CxDebouncer(milliseconds: 300); // 300毫秒防抖，提高响应速度
  final fluwx.Fluwx _fluwx = fluwx.Fluwx();
  late Function(fluwx.WeChatResponse) _responseListener;
  late StreamSubscription<dynamic> _vipApiSubscription;

  @override
  void initState() {
    // _userProvider = Provider.of<UserProvider>(context, listen: false);
    // _userProvider.clearUserInfo();
    super.initState();
    // WidgetsBinding.instance.addObserver(this);
    // 不能在initState中使用Provider.of(context)
    // 我们只需在didChangeDependencies中初始化
    print('初始化了-----');
    _setupWeChatResponseListener();
    
          // 添加 EventBus 监听器
      _vipApiSubscription = EventBus().on<dynamic>('updateVipApi', (event) {
        print('收到 updateVipApi 事件');
        _getResetPage();
      });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    // 确保_userProvider已初始化
    _userProvider = Provider.of<UserProvider>(context, listen: false);
    _userProvider.addListener(_onUserChanged);

    final use = _userProvider.isLoggedIn;
    print('_userProvider: $use');
    _getResetPage();
  }

  // 用户信息变化时的回调
  void _onUserChanged() {
    _debouncer.run(() {
      print('=== 个人中心收到用户信息变化 ===');
      print('当前登录状态: ${_userProvider.isLoggedIn}');
      print('用户信息: ${_userProvider.userInfo}');
      setState(() {
        print('个人中心State更新');
      });
      _getResetPage();
      print('=== 用户信息变化处理完成 ===');
    });
  }

  void _getResetPage() {
    print('_getResetPage调用，登录状态: ${_userProvider.isLoggedIn}');
    if (_userProvider.isLoggedIn) {
      print('用户已登录，开始获取VIP和蝉豆信息');
      _getVipInfo();
      _getChanDou();
    } else {
      print('用户未登录，清空VIP和蝉豆信息');
      setState(() {
        _userVip = {};
        chandouInfo = {'total': 0};
      });
    }
  }

  @override
  void dispose() {
    _debouncer.dispose();
    _fluwx.removeSubscriber(_responseListener);
    _userProvider.removeListener(_onUserChanged); // 移除监听器
    _vipApiSubscription.cancel(); // 取消 EventBus 订阅
    super.dispose();
  }

  // @override
  // void didPopNext() {
  //   final currentRoute = ModalRoute.of(context)?.settings.name;
  //   print('路由变化 ==> 返回到Mine页面');
  //   print('当前路由: $currentRoute');
  //   print('Mine页面重新显示');
  //   // 可以在这里刷新页面数据
  //   // _getResetPage();
  // }

  /// 设置微信响应监听器 - 按照官方demo
  void _setupWeChatResponseListener() {
    _responseListener = (response) {
      if (response is fluwx.WeChatLaunchMiniProgramResponse) {
        print('🎯 小程序跳转响应: isSuccessful=${response.isSuccessful}');
        if (response.isSuccessful) {
          print('✅ 成功跳转到微信小程序');
        } else {
          print('❌ 跳转微信小程序失败');
        }
      }
    };
    _fluwx.addSubscriber(_responseListener);
  }

  /// 跳转到微信小程序
  Future<void> _launchWeChatMiniProgram(path) async {
    try {
      print('🚀 准备跳转微信小程序: gh_31dc613661b0');
      print('📄 目标页面: $path');

      // 检查微信是否已安装
      bool wechatInstalled = await ShareManager.checkWeChatInstalled();
      if (!wechatInstalled) {
        print('❌ 微信未安装，无法跳转小程序');
        return;
      }

      // 获取用户token
      String? token;
      final userProvider = Provider.of<UserProvider>(context, listen: false);
      if (userProvider.isLoggedIn && userProvider.userInfo['token'] != null) {
        token = userProvider.userInfo['token'];
        print('🔑 获取到用户token: $token');
      } else {
        print('⚠️ 用户未登录或token为空，将不带token跳转');
      }

      // 构建带token的完整路径
      String fullPath = path;
      if (token != null && token.isNotEmpty) {
        // 检查路径是否已经包含参数
        String separator = path.contains('?') ? '&' : '?';
        fullPath = '${path}${separator}cx_token=${Uri.encodeComponent(token)}';
      }

      // 跳转到微信小程序 - 使用正确的fluwx API
      print('🚀 开始跳转微信小程序');
      print('🎯 目标小程序: gh_31dc613661b0');
      print('📄 完整页面路径: $fullPath');

      try {
        // 按照官方demo: fluwx.open(target: MiniProgram(username: 'gh_xxx'))
        print('🚀 正在发送小程序跳转请求...');

        await _fluwx.open(
          target: fluwx.MiniProgram(
            username: 'gh_31dc613661b0',
            path: fullPath,
            // miniProgramType: WXMiniProgramType.preview,
          ),
        );

        print('📤 小程序跳转请求已发送，等待响应...');
      } catch (e) {
        print('❌ 调用API异常: $e');
      }
    } catch (e) {
      print('❌ 跳转微信小程序异常: $e');
    }
  }

  _getVipInfo() async {
    try {
      print('开始获取VIP信息...');
      final res = await getUserVip();
      print('VIP API返回原始数据: $res');

      // 检查返回数据结构
      if (res is Map<String, dynamic>) {
        // 如果有data字段，提取data内容
        final vipData = res['data'] as Map<String, dynamic>? ?? res;
        print('处理后的VIP数据: $vipData');

        setState(() {
          _userVip = vipData;
        });
        print('VIP信息更新成功，当前_userVip: $_userVip');
      } else {
        print('VIP API返回数据格式异常: ${res.runtimeType}');
        setState(() {
          _userVip = {};
        });
      }
    } catch (e) {
      print('获取VIP信息失败: $e');
      setState(() {
        _userVip = {};
      });
    }
  }

  void _getChanDou() async {
    try {
      print('开始获取蝉豆信息...');
      final res = await getUserChanDou();
      print('蝉豆API返回原始数据: $res');

      // 检查返回数据结构
      if (res is Map<String, dynamic>) {
        // 如果有data字段，提取data内容
        final chandouData = res['data'] as Map<String, dynamic>? ?? res;
        print('处理后的蝉豆数据: $chandouData');

        setState(() {
          chandouInfo = chandouData;
        });
        print('蝉豆信息更新成功，当前chandouInfo: $chandouInfo');
      } else {
        print('蝉豆API返回数据格式异常: ${res.runtimeType}');
        setState(() {
          chandouInfo = {'total': 0};
        });
      }
    } catch (e) {
      print('获取蝉豆信息失败: $e');
      setState(() {
        chandouInfo = {'total': 0};
      });
    }
  }

  String _getStringDate(obj) {
    return '有效期至 ${DateFormat('yyyy-MM-dd').format(DateTime.fromMillisecondsSinceEpoch(int.parse(obj['expire_at'].toString())))}';
  }

  bool _getNowDate(obj) {
    if (obj == null) {
      return false;
    }
    final expireTimestamp = int.parse(obj['expire_at']);
    print('expireTimestamp:$expireTimestamp');
    final currentTimestamp = DateTime.now().millisecondsSinceEpoch;
    // if (_getOverDate(obj) == '已过期0天') {
    //   return false;
    // }
    return expireTimestamp < currentTimestamp;
  }

  _getOverDate(obj) {
    if (obj == null) {
      return '';
    }
    final expireTimestamp = int.parse(obj['expire_at']);
    // final expireTimestamp = 1748508000000;
    final currentTimestamp = DateTime.now().millisecondsSinceEpoch;
    final differenceInMillis = currentTimestamp - expireTimestamp;

    print('differenceInMillis:$differenceInMillis');
    // If difference is less than a day
    if (differenceInMillis.abs() < 24 * 60 * 60 * 1000) {
      final hours = (differenceInMillis ~/ (1000 * 60 * 60));
      final minutes = ((differenceInMillis % (1000 * 60 * 60)) ~/ (1000 * 60));
      if (hours > 0) {
        return '已过期${hours}小时${minutes}分钟';
      } else {
        return '已过期${minutes}分钟';
      }
    }

    final differenceInDays =
        (differenceInMillis ~/ (1000 * 60 * 60 * 24)).abs();
    return '已过期$differenceInDays天';
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    
    // 确保Provider可用
    return Scaffold(
      // 这个属性对于让内容延伸到状态栏区域很重要
      extendBodyBehindAppBar: true,
      // 使用透明AppBar，高度为0
      appBar: PreferredSize(
        preferredSize: Size.zero,
        child: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          systemOverlayStyle: SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.dark,
            statusBarBrightness: Brightness.light,
          ),
        ),
      ),
      body: GestureDetector(child: contextWidget(context)),
    );
  }

  Widget chandou() {
    return GestureDetector(
      onTap: () {
        Navigator.of(context).pushNamed(RouteName.chandouCenter);
      },
      child: Container(
        height: 26.h,
        padding: EdgeInsets.only(left: 8.w, right: 8.w),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12), // 添加圆角,高度的一半
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          spacing: 4.w,
          children: [
            Image.network(
              resolveCDN('@cdn?21ab12320dfa'),
              width: 14.w,
              height: 14.h,
            ),
                                      Text(
                            (chandouInfo['total'] ?? 0).toString(),
              style: TextStyle(
                color: Colors.black,
                fontWeight: FontWeight.w600,
                fontSize: 16.sp,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget noUserInfo() {
    return Container(
      width: double.infinity,
      color: Colors.transparent,
      child: Row(
        children: [
          Hero(
            tag: 'avatar',
            child: ClipRRect(
              //剪裁为圆角矩形
              borderRadius: BorderRadius.circular(5.0),
              child: Image.asset(
                'asset/images/home/user.png',
                width: 52.w,
                height: 52.h,
              ),
            ),
          ),
          SizedBox(width: 8.w),
          Expanded(
            child: GestureDetector(
              onTap: () {
                LoginManager.startLogin(
                  onComplete: (result) {
                    if (result.success) {
                      // 登录成功处理
                    } else {
                      // 登录失败处理
                    }
                  },
                );
              },
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        children: [
                          Text(
                            '立即登录',
                            style: TextStyle(
                              color: Color(0xFF1C1C1E),
                              fontSize: 16.sp,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          SizedBox(width: 2.w),
                          Icon(
                            CupertinoIcons.chevron_forward,
                            size: 18.sp,
                            color: Color(0xFF1D2129),
                          ),
                        ],
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        '快剪，剪辑快人一步',
                        style: TextStyle(
                          color: Color(0xFF8E8E93),
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget userInfo() {
    // _userProvider 是 late 变量，不会为 null
    final userInfo = _userProvider.userInfo;
    return Container(
      width: double.infinity,
      color: Colors.transparent,
      child: GestureDetector(
        onTap: () {
          _navigateToSettings(context);
        },
        child: Row(
          children: [
            Hero(
              tag: 'avatar',
              child: ClipRRect(
                //剪裁为圆角矩形
                borderRadius: BorderRadius.circular(50),
                child: (userInfo['avatar'] != null &&
                    userInfo['avatar'].toString().isNotEmpty)
                    ? Image.network(
                  userInfo['avatar'],
                  width: 64.w,
                  height: 64.h,
                  errorBuilder: (context, error, stackTrace) {
                    return Image.asset(
                      'asset/images/home/user.png',
                      width: 64.w,
                      height: 64.h,
                    );
                  },
                )
                    : Image.asset(
                  'asset/images/home/user.png',
                  width: 64.w,
                  height: 64.h,
                ),
              ),
            ),
            SizedBox(width: 8.w),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4.h,
              children: [
                Text(
                  userInfo['nickname'] as String? ?? '',
                  style: TextStyle(
                    color: Color(0xFF333333),
                    fontSize: 18.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '快剪，剪辑快人一步',
                  style: TextStyle(
                    color: Color(0xFF999999),
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ),
      )
    );
  }

  void _onVipTap() {
    Navigator.pushNamed(context, RouteName.vip);
  }

  Widget vipInfo(buttonText, desc, onClick) {
    return Consumer<UserProvider>(
      builder: (context, userProvider, child) {
        if (!userProvider.isLoggedIn) {
          return Container();
        }
        return GestureDetector(
          onTap: onClick,
          child: Container(
            width: double.infinity,
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              color: Color(0xFF22262c),
              borderRadius: BorderRadius.circular(12), // 添加圆角,高度的一半
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Image.network(
                        resolveCDN('@cdn?c1c49966e75e'),
                        width: 50.w,
                        height: 24.h,
                      ),
                      Text(
                        desc,
                        style: TextStyle(
                            fontSize: 12.sp, color: Colors.white // 需要指定绘制区域大小
                            ),
                      ),
                    ],
                  ),
                ),
                Container(
                  alignment: Alignment.center,
                  width: 80.w,
                  height: 32.h,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    gradient: const LinearGradient(
                      colors: [
                        Color(0xFF3F96FF),
                        Color(0xFF753FFF),
                      ],
                    ),
                  ),
                  child: Text(
                    buttonText,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget menuItem(String icon, String title, String subTitle, Function onTap,
      {Color? titleColor}) {
    return Material(
      color: Colors.white,
      child: InkWell(
        onTap: () {
          onTap();
        },
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.only(
            top: 16.h,
            bottom: 16.h,
            left: 16.w,
            right: 16.w,
          ),
          child: Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Image.network(resolveCDN(icon), width: 22.w, height: 22.h),
                    SizedBox(width: 8.w),
                    Text(
                      title,
                      style: TextStyle(
                        color: titleColor ?? Color(0xFF333333),
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Row(
                children: [
                  subTitle.isNotEmpty
                      ? Text(
                          subTitle,
                          style: TextStyle(
                            color: Color(0xFF999999),
                            fontSize: 12.sp,
                            fontWeight: FontWeight.w600,
                          ),
                        )
                      : SizedBox(),
                  SizedBox(width: 8.w),
                  Image.network(
                    resolveCDN('@cdn?dcc5f1e8e0d5'),
                    width: 12.w,
                    height: 12.h,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget divider() {
    return Divider(
      color: Color(0x0F000000),
      height: 1,
      thickness: 1,
      indent: 16.0,
      endIndent: 16.0,
    );
  }

  Widget menuList() {
    return Consumer<UserProvider>(
      builder: (context, userProvider, child) {
        return Column(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Container(
                color: Colors.white,
                child: Column(
                  children: [
                    ...(userProvider.isRelease
                        ? [
                            menuItem('@cdn?ba34dd5ed947', '橱窗管理', '一键换高佣', () {
                              if (!userProvider.isLoggedIn) {
                                LoginManager.startLogin(
                                  onComplete: (result) {
                                    if (result.success) {
                                      // 登录成功处理
                                    } else {
                                      // 登录失败处理
                                    }
                                  },
                                );
                                return;
                              }
                              _launchWeChatMiniProgram(
                                  'pagesA/displayWindow/newIndex');
                            }),
                            divider(),
                            menuItem('@cdn?a08c6d859d7f', '抖音号管理', '', () {
                              if (!userProvider.isLoggedIn) {
                                LoginManager.startLogin(
                                  onComplete: (result) {
                                    if (result.success) {
                                      // 登录成功处理
                                    } else {
                                      // 登录失败处理
                                    }
                                  },
                                );
                                return;
                              }
                              _launchWeChatMiniProgram('pagesA/douyin/index');
                            }),
                          ]
                        : []),
                    if (userProvider.isLoggedIn) divider(),
                    menuItem('@cdn?4dcbff04328b', '创作记录', '', () {
                      if (userProvider.isLoggedIn) {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (context) => H5RoutePage(
                              url:
                                  '${AppEnv.h5BaseUrl}/h5/kj/digital-people-task?env=flutter',
                            ),
                          ),
                        );
                      } else {
                        // 未登录，跳转到登录页面
                        Navigator.pushNamed(context, RouteName.normalLogin);
                      }
                    }),
                    divider(),
                    menuItem('@cdn?3cfc70920cb0', '分享APP', '', () {
                      _showShareDialog();
                    }),
                  ],
                ),
              ),
            ),
            SizedBox(height: 12.h),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Container(
                color: Colors.white,
                child: Column(
                  children: [
                    menuItem('@cdn?56071ad28d4f', '联系专属客服', '', () {
                      if (!userProvider.isLoggedIn) {
                        // 未登录，跳转到登录页面
                        Navigator.pushNamed(context, RouteName.normalLogin);
                        return;
                      }
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (context) => H5RoutePage(
                            url: '${AppEnv.h5BaseUrl}/feedback/index?from=chan_kuai_jian',
                            title: '我的客服'
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
            SizedBox(height: 12.h),
            if (userProvider.isLoggedIn)
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  color: Colors.white,
                  child: Column(
                    children: [
                      menuItem('@cdn?549356aa8201', '系统设置', '', () {
                        _navigateToSettings(context);
                      }),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget contextWidget(BuildContext context) {
    // 使用Consumer来监听UserProvider的变化
    return Consumer<UserProvider>(
      builder: (context, userProvider, child) {
        return Container(
          color: Color(0xFFF6F6F6),
          child: Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                child: Image.asset(
                  'asset/images/home/背景.png',
                  width: MediaQuery.of(context).size.width,
                  fit: BoxFit.cover, // 确保图片覆盖整个区域
                  height: 316.h,
                ),
              ),
              Container(
                width: double.infinity,
                padding: EdgeInsets.only(left: 12.w, right: 12.w, top: 12.h),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(height: 44.h),
                    // 在这里弄一个切换接口环境的功能，通过长按显示，三个checkbox,分别是test、stage、prod
                    GestureDetector(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [if (userProvider.isLoggedIn) chandou()],
                      ),
                    ),
                    if (userProvider.isLoggedIn) userInfo() else noUserInfo(),
                    SizedBox(height: 8.h),
                    // VIP信息显示 - 新用户开通会员
                    Builder(
                      builder: (context) {
                        final hasFreeProp = _userVip.containsKey('free');
                        final isFree = _userVip['free'] == true;
                        final hasVersionInfo =
                            _userVip.containsKey('vip_version_info');
                        final expireAt =
                            _userVip['vip_version_info']?['expire_at'];
                        final isExpireAtZero = expireAt == '0';

                        print('=== VIP显示条件检查 ===');
                        print('_userVip: $_userVip');
                        print('hasFreeProp: $hasFreeProp');
                        print('isFree: $isFree');
                        print('hasVersionInfo: $hasVersionInfo');
                        print('expireAt: $expireAt');
                        print('isExpireAtZero: $isExpireAtZero');

                        if (hasFreeProp &&
                            isFree &&
                            hasVersionInfo &&
                            isExpireAtZero) {
                          print('显示：开通会员');
                          return vipInfo('开通会员', '开通VIP享超多无限制权益', () {
                            TrackEvent.report('Mine', 'Click', 'Pay', '', '{}');
                            _onVipTap();
                          });
                        } else {
                          print('不显示开通会员按钮');
                          return SizedBox.shrink();
                        }
                      },
                    ),
                    // VIP信息显示 - 过期会员续费
                    Builder(
                      builder: (context) {
                        final hasVersionInfo =
                            _userVip.containsKey('vip_version_info');
                        final vipVersionInfo = _userVip['vip_version_info'];
                        final expireAt = vipVersionInfo?['expire_at'];
                        final isExpired = vipVersionInfo != null &&
                            _getNowDate(vipVersionInfo);

                        print('=== 过期会员检查 ===');
                        print('hasVersionInfo: $hasVersionInfo');
                        print('vipVersionInfo: $vipVersionInfo');
                        print('expireAt: $expireAt');
                        print('isExpired: $isExpired');

                        if (hasVersionInfo &&
                            vipVersionInfo != null &&
                            expireAt != '0' &&
                            isExpired) {
                          print('显示：立即续费');
                          return vipInfo(
                            '立即续费',
                            _getOverDate(vipVersionInfo),
                            _onVipTap,
                          );
                        } else {
                          print('不显示续费按钮');
                          return SizedBox.shrink();
                        }
                      },
                    ),
                    // VIP信息显示 - 有效会员
                    Builder(
                      builder: (context) {
                        final hasVersionInfo =
                            _userVip.containsKey('vip_version_info');
                        final vipVersionInfo = _userVip['vip_version_info'];
                        final isValid = vipVersionInfo != null &&
                            !_getNowDate(vipVersionInfo);

                        print('=== 有效会员检查 ===');
                        print('hasVersionInfo: $hasVersionInfo');
                        print('vipVersionInfo: $vipVersionInfo');
                        print('isValid: $isValid');

                        if (hasVersionInfo &&
                            vipVersionInfo != null &&
                            isValid) {
                          print('显示：会员中心');
                          return vipInfo(
                            '会员中心',
                            _getStringDate(vipVersionInfo),
                            _onVipTap,
                          );
                        } else {
                          print('不显示会员中心按钮');
                          return SizedBox.shrink();
                        }
                      },
                    ),
                    SizedBox(height: 12.h),
                    menuList(),
                    if (AppEnv.checkEnvironment() != 'release')
                      TextButton(
                        onPressed: () {
                          // 创建TextEditingController来管理输入框的值
                          final proxyIpController = TextEditingController(
                            text: AppEnv.proxyIp,
                          );
                          final proxyPortController = TextEditingController(
                            text: AppEnv.proxyPort,
                          );
                          bool proxyEnabled = AppEnv.proxyEnabled;
                          String envStr = AppEnv.checkEnvironment();
                          UserProvider userProvider = Provider.of<UserProvider>(
                            context,
                            listen: false,
                          );
                          bool isRelease = userProvider.isRelease;
                          showDialog(
                            context: context,
                            builder: (BuildContext context) {
                              return StatefulBuilder(
                                builder: (context, setState) {
                                  return AlertDialog(
                                    title: Text('当前环境$envStr'),
                                    content: SingleChildScrollView(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '选择环境',
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          CheckboxListTile(
                                            title: Text('测试环境'),
                                            value: AppEnv.environment ==
                                                Environment.test,
                                            onChanged: (bool? value) async {
                                              if (value == true) {
                                                await AppEnv.init(
                                                  env: Environment.test,
                                                );
                                                setState(() {});
                                                Navigator.pop(context);
                                                Phoenix.rebirth(context);
                                              }
                                            },
                                          ),
                                          CheckboxListTile(
                                            title: Text('预发布环境'),
                                            value: AppEnv.environment ==
                                                Environment.stage,
                                            onChanged: (bool? value) async {
                                              if (value == true) {
                                                await AppEnv.init(
                                                  env: Environment.stage,
                                                );
                                                setState(() {});
                                                Navigator.pop(context);
                                                Phoenix.rebirth(context);
                                              }
                                            },
                                          ),
                                          CheckboxListTile(
                                            title: Text('生产环境'),
                                            value: AppEnv.environment ==
                                                Environment.release,
                                            onChanged: (bool? value) async {
                                              if (value == true) {
                                                await AppEnv.init(
                                                  env: Environment.release,
                                                );
                                                print('当前环境: ${AppEnv.environment}');
                                                setState(() {});
                                                Navigator.pop(context);
                                                Phoenix.rebirth(context);
                                              }
                                            },
                                          ),
                                          SizedBox(height: 20),
                                          Text(
                                            '审核模式',
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          SwitchListTile(
                                            title: Text('审核模式'),
                                            value: isRelease,
                                            onChanged: (bool value) {
                                              isRelease = value;
                                              userProvider
                                                  .setIsRelease(isRelease);
                                            },
                                          ),
                                          Text(
                                            '代理配置',
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          SwitchListTile(
                                            title: Text('启用代理'),
                                            value: proxyEnabled,
                                            onChanged: (bool value) {
                                              setState(() {
                                                proxyEnabled = value;
                                              });
                                            },
                                          ),
                                          Padding(
                                            padding: EdgeInsets.symmetric(
                                              horizontal: 16,
                                            ),
                                            child: TextField(
                                              controller: proxyIpController,
                                              decoration: InputDecoration(
                                                labelText: '代理IP',
                                                hintText: '输入代理IP地址',
                                              ),
                                              enabled: proxyEnabled,
                                            ),
                                          ),
                                          SizedBox(height: 10),
                                          Padding(
                                            padding: EdgeInsets.symmetric(
                                              horizontal: 16,
                                            ),
                                            child: TextField(
                                              controller: proxyPortController,
                                              decoration: InputDecoration(
                                                labelText: '代理端口',
                                                hintText: '输入代理端口',
                                              ),
                                              enabled: proxyEnabled,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () {
                                          Navigator.pop(context);
                                        },
                                        child: Text('取消'),
                                      ),
                                      TextButton(
                                        onPressed: () {
                                          Navigator.pop(context);
                                          Navigator.pushNamed(
                                              context, RouteName.douyinExample);
                                        },
                                        child: Text('抖音测试',
                                            style:
                                                TextStyle(color: Colors.red)),
                                      ),
                                      TextButton(
                                        onPressed: () {
                                          Navigator.pop(context);
                                          Navigator.pushNamed(
                                              context, RouteName.shareDemo);
                                        },
                                        child: Text('分享演示',
                                            style:
                                                TextStyle(color: Colors.blue)),
                                      ),
                                      TextButton(
                                        onPressed: () async {
                                          // 保存代理配置
                                          await AppEnv.updateProxyConfig(
                                            proxyIp: proxyIpController.text,
                                            proxyPort: proxyPortController.text,
                                            enabled: proxyEnabled,
                                          );
                                          Navigator.pop(context);
                                          // 重启应用以应用新的代理配置
                                          Phoenix.rebirth(context);
                                        },
                                        child: Text('确定'),
                                      ),
                                    ],
                                  );
                                },
                              );
                            },
                          );
                        },
                        child: Text('切换环境'),
                      ),
                    // TextButton(
                    //   onPressed: () {
                    //     Navigator.pushNamedAndRemoveUntil(
                    //         context,
                    //         '/h5_route_page',
                    //             (Route<dynamic> route) => false,  // 返回false表示移除所有之前的路由
                    //         arguments: {
                    //           'url': 'https://cx-h5app-test.cds8.cn/h5/kj/user'
                    //         }
                    //     );
                    //     // Navigator.of(context).pushNamed(RouteName.vip);
                    //     // return;
                    //     // BuyVipSheet.show(context, onClose: () {}, onOk: () {});
                    //   },
                    //   child: Text('开通会员'),
                    // ),
                    // TextButton(
                    //   onPressed: () {
                    //     Navigator.of(context).pushNamed(RouteName.payChandou);
                    //     // BuyChandouSheet.show(context, onClose: () {}, onOk: () {});
                    //   },
                    //   child: Text('充值'),
                    // ),
                    // SizedBox(height: 24),
                    // 用户信息展示或登录按钮
                    // isLogin
                    //     ? ElevatedButton(
                    //       onPressed: () {
                    //         // 这里可以添加退出登录逻辑
                    //       },
                    //       child: Text('退出登录'),
                    //     )
                    //     : ElevatedButton(
                    //       onPressed: () {
                    //         // 这里可以添加跳转到登录页面的逻辑
                    //       },
                    //       child: Text('去登录'),
                    //     ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

// 当路由被推入时调用
// @override
// void didPush() {
//   print('路由变化 ==> Mine页面被推入栈');
//   print('当前路由: ${ModalRoute.of(context)?.settings.name}');
// }
//
// // 当路由被弹出时调用
// @override
// void didPop() {
//   print('路由变化 ==> Mine页面被弹出栈');
//   print('当前路由: ${ModalRoute.of(context)?.settings.name}');
// }
//
// // 当新路由被推入时调用
// @override
// void didPushNext() {
//   final nextRoute = ModalRoute.of(context)?.settings.name;
//   print('路由变化 ==> Mine页面被覆盖');
//   print('当前路由: $nextRoute');
//   print('Mine页面进入后台');
// }

// 当前面的路由被弹出时调用

  /// 导航到设置页面，但先检查登录状态
  void _navigateToSettings(BuildContext context) {
    final userProvider = Provider.of<UserProvider>(context, listen: false);

    if (userProvider.isLoggedIn) {
      // 已登录，直接跳转到设置页面
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const SettingPage(),
        ),
      );
    } else {
      // 未登录，跳转到登录页面
      Navigator.pushNamed(context, RouteName.normalLogin);
    }
  }

  /// 显示分享弹窗 - 使用更新的UI组件
  void _showShareDialog() {
    // 创建分享数据
    final shareData = ShareData(
      title: '快剪 - 剪辑快人一步',
      description: '专业的视频剪辑工具，让你的创作更精彩！',
      url: '${AppEnv.h5BaseUrl}/h5/kj/download',
      imageUrl: '${AppEnv.h5BaseUrl}/assets/app-icon.png',
    );

    // 显示分享弹窗
    SharePopupView.show(
      context: context,
      shareData: shareData,
    );
  }
}
