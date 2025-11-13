import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../provider/user_provider.dart';
import '../../../utils/storage_util.dart';
import 'package:flutter_module/services/common_service.dart';
import '../../../components/update_app/check_app_version.dart'
    show checkAppVersion;
import '../../../config/common_config.dart' show commonConfig;
import 'package:flutter_module/components/update_app/update_app.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../home.dart';
import '../../../routes/route_name.dart';
import '../../../utils/tool/sp_util.dart';
import '../../../constants/cache_constants.dart';
import '../../../utils/native_bridge.dart';

class HomeDialogManager extends StatefulWidget {
  final Widget child;

  const HomeDialogManager({
    Key? key,
    required this.child,
  }) : super(key: key);

  @override
  State<HomeDialogManager> createState() => _HomeDialogManagerState();

  /// 全局单例
  static _HomeDialogManagerState? _instance;

  /// 获取当前HomeDialogManager的State
  static _HomeDialogManagerState? of(BuildContext context) {
    return _instance ??
        context.findAncestorStateOfType<_HomeDialogManagerState>();
  }

  /// 获取全局实例
  static _HomeDialogManagerState? get instance => _instance;
}

class _HomeDialogManagerState extends State<HomeDialogManager> {
  late UserProvider _userProvider;

  bool _hasShownUpdateDialog = false;

  /// 刷新弹窗状态
  void refreshDialogs() {
    if (!mounted) return;
    setState(() {
      _hasShownUpdateDialog = false;
    });
    getAppVersionApi();
    _showActivityDialog();
  }

  @override
  void initState() {
    super.initState();
    HomeDialogManager._instance = this;
    // checkAppVersion(); // 更新APP版本检查
    // getAppVersionApi();
    _showActivityDialog();
    _handleAppResumed();
    _userProvider = context.read<UserProvider>();
    // 延迟检查弹窗，避免和其他初始化冲突
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // _showUpdateDialog();
    });
  }

  void didChangeAppLifecycleState(AppLifecycleState state) async {
    switch (state) {
      case AppLifecycleState.resumed:
        debugPrint('应用程序可见，前台激活状态');
        // 可以在这里刷新数据
        await _handleAppResumed();

        break;
      case AppLifecycleState.inactive:
        debugPrint('应用程序处于不活跃状态，无法响应用户输入');
        break;
      case AppLifecycleState.paused:
        debugPrint('应用程序处于后台状态，完全不可见');
        break;
      case AppLifecycleState.detached:
        debugPrint('应用程序已从 Flutter 引擎分离');
        break;
      case AppLifecycleState.hidden:
        debugPrint('应用程序被隐藏但仍在运行（如多窗口模式）');
        break;
    }
  }

  Future<void> _handleAppResumed() async {
    final String? currentRoute = _getCurrentTopRoute();

    if (currentRoute != '/appMain') {
      return;
    }

    _handleClipboardData();
  }

  /// 处理剪贴板数据
  void _handleClipboardData() async {
    try {
      // 添加延迟，确保应用完全启动后再访问剪贴板
      await Future.delayed(const Duration(milliseconds: 500));

      // 检查是否已经mounted，避免在组件销毁后执行
      if (!mounted) return;

      // 检查用户是否已经同意隐私政策
      final sp = await SpUtil.getInstance();
      final hasAgreedPrivacy = await sp.getData<bool>(CacheConstants.privacyAgreedKey, defValue: false);
      
      if (!hasAgreedPrivacy) {
        debugPrint('用户未同意隐私政策，跳过剪贴板数据读取');
        return;
      }

      // 获取剪贴板数据
      final clipboardData = await Clipboard.getData(Clipboard.kTextPlain);

      // 检查剪贴板内容
      if (clipboardData != null &&
          clipboardData.text != null &&
          clipboardData.text!.isNotEmpty) {
        final clipText = clipboardData.text!.trim();
        debugPrint('处理剪贴板文本: $clipText');

        // 简单验证是否包含可能的视频链接
        if (_isValidVideoUrl(clipText)) {
          await _processClipboardUrl(clipText);
        } else {
          debugPrint('剪贴板内容不是有效的视频链接');
        }
        await Clipboard.setData(const ClipboardData(text: ''));
      }
    } catch (e) {
      print(e);
    }
  }

  /// 处理剪贴板URL
  Future<void> _processClipboardUrl(String url) async {
    try {
      final res = await getParseUrlToId({'url': url});
      final dynamic data = res is Map ? res : null;

      if (data['code'] != 0) {
        return;
      }

      if (data['data']['product_id'] != '' || data['data']['aweme_id'] != '') {
        _showQuickClipDialog(url, data['data']);
      }

    } catch (e) {
      debugPrint('Error processing clipboard URL: $e');
    }
  }

  /// 显示一键快剪弹窗
  void _showQuickClipDialog(String url, Map<String, dynamic> data) {
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: '',
      transitionDuration: Duration(milliseconds: 300),
      pageBuilder: (context, animation, secondaryAnimation) => Center(
        child: ScaleTransition(
          scale: CurvedAnimation(parent: animation, curve: Curves.easeOut),
          child: _buildQuickClipDialogContent(url, data),
        ),
      ),
    );
  }

  /// 构建一键快剪弹窗内容
  Widget _buildQuickClipDialogContent(String url, Map<String, dynamic> data) {
    return Container(
      width: 311.w,
      padding: EdgeInsets.symmetric(horizontal: 24.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(height: 24.h),
          Text(
            '一键快剪同款视频',
            style: TextStyle(
              fontSize: 18.sp,
              fontWeight: FontWeight.w600,
              color: Color(0xFF111111),
              decoration: TextDecoration.none,
            ),
          ),
          SizedBox(height: 8.h),
          Text(
            '检测到您的剪贴板中的抖音链接${url}是否生成同款爆单视频',
            style: TextStyle(
              fontSize: 14.sp,
              fontWeight: FontWeight.w400,
              color: Color(0xFF4E5969),
              decoration: TextDecoration.none,
            ),
          ),
          SizedBox(height: 24.h),
          _buildClipButton(data),
          _buildCancelButton(),
          SizedBox(height: 8.h),
        ],
      ),
    );
  }

  /// 构建快剪按钮
  Widget _buildClipButton(Map<String, dynamic> data) {
    return GestureDetector(
      onTap: () {
        Navigator.pop(context);
        if (!mounted) return;

        try {
          if (_userProvider.isLoggedIn) {
            print(data);
            if (data.containsKey('product_id') && data['product_id'] != '') {
              final home = context.findAncestorStateOfType<HomeState>();
              if (home != null) {
                home.showHotVideoBottomSheet(data['product_id']);
              }
            } else {
              Navigator.pushNamed(context, RouteName.loading, arguments: {
                'aweme_id': data['aweme_id'],
                'clipScene': 'VideoCut',
                'aweme_type': data['aweme_type'],
                'product_id': ''
              });
            }
          } else {
            Navigator.pushNamed(context, RouteName.normalLogin);
          }
        } catch (e) {
          debugPrint('Error in clip button: $e');
          Navigator.pushNamed(context, RouteName.normalLogin);
        }
      },
      child: Container(
        width: double.infinity,
        height: 46.h,
        decoration: BoxDecoration(
          color: Color(0xFF22262C),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Center(
          child: Text(
            '一键快剪',
            style: TextStyle(
              fontSize: 16.sp,
              fontWeight: FontWeight.w600,
              color: Colors.white,
              decoration: TextDecoration.none,
            ),
          ),
        ),
      ),
    );
  }

  /// 构建取消按钮
  Widget _buildCancelButton() {
    return GestureDetector(
      onTap: () => Navigator.pop(context),
      child: Container(
        width: double.infinity,
        height: 46.h,
        child: Center(
          child: Text(
            '取消',
            style: TextStyle(
              fontSize: 16.sp,
              fontWeight: FontWeight.w600,
              color: Colors.black,
              decoration: TextDecoration.none,
            ),
          ),
        ),
      ),
    );
  }

  /// 获取当前顶部路由
  String? _getCurrentTopRoute() {
    NavigatorState? navigator = Navigator.of(context);
    Route<dynamic>? topRoute;
    navigator.popUntil((route) {
      topRoute = route;
      return true;
    });
    return topRoute?.settings.name;
  }

  /// 验证是否为有效的视频URL
  bool _isValidVideoUrl(String text) {
    // 检查是否包含常见的视频平台域名
    final videoPatterns = [
      'douyin.com',
      'tiktok.com',
      'v.douyin.com',
      'www.douyin.com',
      'vm.tiktok.com',
      'vt.tiktok.com',
    ];

    final lowerText = text.toLowerCase();
    return videoPatterns.any((pattern) => lowerText.contains(pattern)) ||
        text.startsWith('http') && text.length > 10;
  }

  void getAppVersionApi() async {
    // 检查今天是否已经显示过更新弹窗
    final hasShownToday = await StorageUtil.hasUpdateDialogShownToday();
    if (hasShownToday) {
      return;
    }
    final res = await getAppVersion();
    res as Map;
    if (res['data']['is_latest']) {
      return;
    }

    showGeneralDialog(
      // ignore: use_build_context_synchronously
      context: commonConfig.getGlobalContext,
      barrierDismissible: false, // 是否点击其他区域消失
      barrierLabel: "",
      barrierColor: Colors.black54, // 遮罩层背景色
      transitionDuration: const Duration(milliseconds: 150), // 弹出的过渡时长
      transitionBuilder: (
        BuildContext context,
        Animation<double> animation,
        Animation<double> secondaryAnimation,
        Widget child,
      ) {
        // 显示的动画组件
        return ScaleTransition(
          scale: Tween<double>(begin: 0, end: 1).animate(animation),
          child: child,
        );
      },
      pageBuilder: (context, animation, secondaryAnimation) {
        return Dialog(
          backgroundColor: Colors.transparent, // 背景颜色
          child: UpdateAppVersion(
              version: res['data']['latest_version'], // 版本号
              info: res['data']['latest_version_info']['desc'], // 更新内容介绍
              // ios是苹果应用商店地址
              iosUrl: res['data']['latest_version_info']['url'],
              androidUrl: res['data']['latest_version_info']['url'],
              force: res['data']['latest_version_info']['force'] ?? false),
        );
      },
    ).then((v) async {
      // 弹窗关闭时，标记今天已经显示过
      await StorageUtil.markUpdateDialogShownToday();
    });
  }

  // 更新弹窗检查逻辑
  Future<bool> _shouldShowUpdateDialog() async {
    if (_hasShownUpdateDialog) return false;

    // 这里可以添加版本检查逻辑
    return false;
  }

  /// 显示活动弹窗
  void _showActivityDialog() async {
    try {
      // 检查是否已经显示过
      bool hasShown = await StorageUtil.hasActivityDialogShown();
      if (hasShown) return;

      // 标记为已显示
      await StorageUtil.markActivityDialogAsShown();

      showGeneralDialog(
        context: context,
        barrierDismissible: true,
        barrierLabel: '',
        transitionDuration: Duration(milliseconds: 300),
        pageBuilder: (context, animation, secondaryAnimation) => Center(
          child: ScaleTransition(
            scale: CurvedAnimation(
              parent: animation,
              curve: Curves.easeOut,
            ),
            child: _buildActivityDialogContent(),
          ),
        ),
      );
    } catch (e) {
      debugPrint('Error showing activity dialog: $e');
    }
  }

  /// 构建活动弹窗内容
  Widget _buildActivityDialogContent() {
    return Container(
      width: 313,
      height: 312,
      decoration: BoxDecoration(color: Colors.transparent),
      child: GestureDetector(
        onTap: () {
          Navigator.pop(context);

          if (!mounted) return;

          try {
            if (_userProvider.isLoggedIn) {
              // 处理已登录用户的点击
            } else {
              NativeBridge.openUserLogin();
            }
          } catch (e) {
            debugPrint('Error in activity dialog: $e');
            // NativeBridge.openUserLogin();
          }
        },
        child: Image.asset(
          'asset/images/home/activity.png',
          width: double.infinity,
          fit: BoxFit.fitWidth,
        ),
      ),
    );
  }

  @override
  void dispose() {
    if (HomeDialogManager._instance == this) {
      HomeDialogManager._instance = null;
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        // 开发模式下的刷新按钮
        // Positioned(
        //   top: MediaQuery.of(context).padding.top + 10,
        //   right: 10,
        //   child: GestureDetector(
        //     onTap: refreshDialogs,
        //     child: Container(
        //       width: 40,
        //       height: 40,
        //       decoration: BoxDecoration(
        //         color: Colors.black.withOpacity(0.6),
        //         borderRadius: BorderRadius.circular(20),
        //       ),
        //       child: const Icon(
        //         Icons.refresh,
        //         color: Colors.white,
        //         size: 24,
        //       ),
        //     ),
        //   ),
        // ),
      ],
    );
  }
}
