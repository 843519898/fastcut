import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/gestures.dart';
import '../../constants/cache_constants.dart';
import '../../routes/route_name.dart';
import '../../config/app_config.dart' show AppConfig;
import '../../utils/tool/sp_util.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'dart:async';
import 'package:flutter_module/components/toolwebs/webview_page.dart';
import '../../utils/app_setup/index.dart' show appSetupInit;
import '../../provider/user_provider.dart';
import 'package:provider/provider.dart';
import '../../../config/app_env.dart';
import '../../utils/third_party_init.dart';

/// 闪屏页。
class SplashPage extends StatefulWidget {
  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> {
  Widget? child;

  @override
  void initState() {
    super.initState();
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
      systemNavigationBarColor: Colors.white,
      systemNavigationBarIconBrightness: Brightness.dark,
    ));
    _initAsync();
    _initSplash(); // 注意：这里不需要await，因为initState不能是异步的
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _initAsync() async {
    /// 调试阶段，直接跳过此组件
    if (AppConfig.notSplash && mounted) {
      // Navigator.pushReplacementNamed(context, RouteName.appMain);
    }
  }

  Future<void> _initSplash() async {
    if (!mounted) return;

    // 初始化环境配置
    await AppEnv.init();
    
    // 检查是否已经同意过隐私协议
    final sp = await SpUtil.getInstance();
    final hasAgreed = await sp.getData<bool>(CacheConstants.privacyAgreedKey, defValue: false);

    if (!hasAgreed) {
      // 延迟显示隐私协议，避免导航冲突
      await Future.delayed(const Duration(milliseconds: 100));
      if (!mounted) return;

      final agreed = await _showPrivacyAgree();
      if (!agreed) {
        SystemNavigator.pop(); // 如果用户不同意，退出应用
        return;
      }
    }

    // 在进入主页面前，快速拉取审核开关（短超时，避免长阻塞）
    if (!mounted) return;
    try {
      final userProvider = Provider.of<UserProvider>(context, listen: false);
      await userProvider.getAppCtrl().timeout(
        const Duration(seconds: 2),
        onTimeout: () {
          print('preload getAppCtrl 超时，继续进入主页面');
        },
      );
    } catch (e) {
      print('preload getAppCtrl 异常，继续进入主页面: $e');
    }

    // 进入主页面
    if (!mounted) return;
    Navigator.pushReplacementNamed(context, RouteName.appMain);

    // 后台异步执行SDK初始化，避免阻塞主线程
    _performBackgroundInitialization();
  }

  /// 在后台执行初始化操作，避免阻塞主线程
  void _performBackgroundInitialization() async {
    try {
      // 使用Isolate或Future来避免阻塞主线程
      await Future.microtask(() async {
        // 用户已同意，初始化SDK（不包含 getAppCtrl，避免重复）
        await appSetupInit();
        
        // 在隐私同意后初始化需要隐私权限的SDK（例如友盟推送）
        try {
          await ThirdPartyInit.initPrivacyRelatedSDKs();
        } catch (e) {
          print('初始化隐私相关SDK异常: $e');
        }
        
        print('后台初始化完成');
      });
    } catch (e) {
      print('后台初始化异常: $e');
      // 即使初始化失败，也不影响应用正常使用
    }
  }

  Future<bool> _showPrivacyAgree() async {
    if (!mounted) return false;

    final result = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: false, // 禁止点击外部关闭
      barrierLabel: '',
      transitionDuration: Duration(milliseconds: 300),
      pageBuilder: (context, animation, secondaryAnimation) => WillPopScope(
        onWillPop: () async => false, // 禁止返回键关闭
        child: Center(
          child: ScaleTransition(
            scale: CurvedAnimation(
              parent: animation,
              curve: Curves.easeOut,
            ),
            child: Container(
              width: 313.w,
              padding: EdgeInsets.all(24.w),
              decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12.r)),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.7, // 设置最大高度为屏幕高度的70%
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.start,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                  Text('用户协议和隐私政策',
                      style: TextStyle(
                          color: Colors.black,
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w500,
                          decoration: TextDecoration.none)),
                  SizedBox(height: 12.h),
                  Text.rich(
                    TextSpan(
                      style: const TextStyle(
                          color: Colors.black,
                          fontSize: 12,
                          fontWeight: FontWeight.w400,
                          decoration: TextDecoration.none,
                          height: 1.5),
                      children: [
                        const TextSpan(text: '欢迎使用蝉快剪，我们根据法律法规及监管政策，修订了'),
                        TextSpan(
                          text: '《用户协议》',
                          style: const TextStyle(
                              color: Color(0xFF165DFF),
                              fontWeight: FontWeight.w500),
                          recognizer: TapGestureRecognizer()
                            ..onTap = () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (context) => WebViewPage(
                                    url:
                                        'https://h5app.chanxuan.com/h5/kj/user',
                                    title: '用户协议',
                                  ),
                                ),
                              );
                            },
                        ),
                        const TextSpan(text: '和'),
                        TextSpan(
                          text: '《隐私政策》',
                          style: const TextStyle(
                              color: Color(0xFF165DFF),
                              fontWeight: FontWeight.w500),
                          recognizer: TapGestureRecognizer()
                            ..onTap = () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (context) => WebViewPage(
                                    url:
                                        'https://h5app.chanxuan.com/h5/kj/privacy',
                                    title: '隐私协议',
                                  ),
                                ),
                              );
                            },
                        ),
                        const TextSpan(
                            text:
                                '，请您仔细阅读并确保充分理解相关条款，特别是以加粗方式进行标识的条款。\n1.您可以通过《隐私政策》了解我们如何手机、使用、存储您的个人信息，以及您拥有哪些权利等事宜\n2.您在使用蝉快剪时，我们会向您申请相关权限：粗略定位（友盟为开发者提供反作弊功能，同时校验地域分布数据，包括设备MAC地址、软件安装列表）、访问剪贴板（用于自动识别），其他功能所必须的权限，我们会主动向您申请\n3.为了保障软件与服务的安全运营、运营的的质量及效率，我们将采集您的SIM卡信息，设备信息（包括IMEI、MEID、Android ID、IMSI、GUID、MAC地址）\n4.我们会努力采取各种安全技术保护您的个人信息，未经您的同意，我们不向第三方主动提供、分享您的信息\n5.您还可访问、更正、删除您的个人信息，我们也会提供注销、投诉方式'),
                      ],
                    ),
                  ),
                  SizedBox(height: 12.h),
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(8.r),
                      onTap: () async {
                        // 保存用户同意状态
                        final sp = await SpUtil.getInstance();
                        await sp.setData(CacheConstants.privacyAgreedKey, true);
                        Navigator.of(context).pop(true); // 返回true表示用户同意
                      },
                      child: Container(
                        width: double.infinity,
                        height: 40.h,
                        decoration: BoxDecoration(
                            color: Colors.black,
                            borderRadius: BorderRadius.circular(8.r)),
                        child: Center(
                          child: Text('同意',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12.sp,
                                  fontWeight: FontWeight.w400,
                                  decoration: TextDecoration.none)),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: 8.h),
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(8.r),
                      onTap: () {
                        Navigator.of(context).pop(false); // 返回false表示用户不同意
                        SystemNavigator.pop(); // 退出应用
                      },
                      child: Container(
                        width: double.infinity,
                        height: 40.h,
                        decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8.r)),
                        child: Center(
                          child: Text('不同意',
                              style: TextStyle(
                                  color: Colors.black,
                                  fontSize: 12.sp,
                                  fontWeight: FontWeight.w400,
                                  decoration: TextDecoration.none)),
                        ),
                      ),
                    ),
                  )
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return result ?? false; // 如果result为null（对话框被异常关闭），返回false
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      body: Stack(
        children: <Widget>[
          Positioned(
            top: 200.h,
            right: -90.w,
            child: Opacity(
              opacity: 0.04,
              child: Image.asset('asset/images/home/logo.png', width: 400.w),
            ),
          ),
          Positioned(
            top: 270.h,
            left: 0,
            right: 0,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Image.asset('asset/images/home/new_logo.png', width: 44.w),
                    SizedBox(width: 8.w),
                    Image.asset('asset/images/home/Group.png', width: 97.w),
                  ],
                ),
                SizedBox(height: 16.h),
                Center(
                  child: Text(
                    '剪辑上快剪 创作快人一步',
                    style: TextStyle(
                      fontSize: 14.sp,
                      color: Color(0xFF4E5969),
                    ),
                  ),
                ),
                SizedBox(height: 40.h),
                // 添加加载指示器，提升用户体验
                SizedBox(
                  width: 20.w,
                  height: 20.w,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.0,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      Color(0xFF4E5969).withOpacity(0.6),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      resizeToAvoidBottomInset: false,
    );
  }
}
