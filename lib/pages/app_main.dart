import 'package:ana_page_loop/ana_page_loop.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:jh_debug/jh_debug.dart';
import 'package:provider/provider.dart';
import '../../routes/route_name.dart';

import '../../config/app_config.dart';
import '../../components/exit_app_interceptor/exit_app_interceptor.dart';
import '../../provider/global.p.dart';
import '../../provider/user_provider.dart';
import '../../utils/tool/token_manager.dart';
import 'home/home.dart';
import 'mine/index.dart';
import 'tools/tools.dart';
// import 'my_personal/my_personal.dart';
// import 'search/search.dart';
// import 'hot/hot.dart';
// import 'home/home.dart';
import 'materials/materials.dart';
import 'order/order.dart';

/// [params] 别名路由传递的参数
/// [params.pageId] 跳转到指定tab页面（0第一页），如果不是别名路由跳转的话，又想实现跳转到指定tab页面，推荐别名路由跳转方式。
///```dart
/// // 手动传入参数跳转路由方式如下：
/// Navigator.of(context).push(
///   MaterialPageRoute(
///     builder: (context) => BarTabs(
///       params: {'pageId': 2}, // 跳转到tabs的第三个页面
///     ),
///   )
/// );
///
/// // 别名路由跳转方式如下：
/// Navigator.pushNamed(context, '/testDemo', arguments: {
///   'pageId': 2,
/// });
/// ```
class AppMain extends StatefulWidget {
  final dynamic params;

  const AppMain({
    super.key,
    this.params,
  });

  @override
  State<AppMain> createState() => _AppMainState();
  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DiagnosticsProperty('params', params));
  }
}

class _AppMainState extends State<AppMain>
    with PageViewListenerMixin, AutomaticKeepAliveClientMixin {
  int currentIndex = 0; // 接收bar当前点击索引
  bool physicsFlag = true; // 是否禁止左右滑动跳转tab
  late GlobalStore appPageStore;
  late PageController pageController;
  // 冻结本会话的 isRelease，避免运行时改变 Tab 数量引起抖动
  late bool sessionIsRelease;
  @override
  bool get wantKeepAlive => true;

  final GlobalKey<HomeState> homeKey = GlobalKey<HomeState>();

  // Tab切换方法
  void switchToTab(int tabIndex) {
    if (tabIndex >= 0 && tabIndex < appBottomBar.length) {
      setState(() {
        currentIndex = tabIndex;
      });
      pageController.jumpToPage(tabIndex);
    }
  }

  // 自定义底部导航图标
  List<Map<String, dynamic>> get appBottomBar {
    // 使用会话内冻结的 isRelease
    final List<Map<String, dynamic>> tabs = [
      {
        'title': '首页',
        'route': 'main',
        'body': Home(key: homeKey, onTabChange: switchToTab),
        'icon': Icons.home,
      },
      {
        'title': '素材',
        'route': 'material',
        'body': Materials(),
        'icon': Icons.home,
      },
    ];

    // 只有在 isRelease 为 true 时才添加工具页面（会话内固定）
    if (sessionIsRelease) {
      tabs.add({
        'title': '工具',
        'route': 'tools',
        'body': Tools(),
        'icon': Icons.home,
      });
    }

    // 添加剩余的标签页
    tabs.addAll([
      {
        'title': '收益',
        'route': 'order',
        'body': Order(),
        'icon': Icons.home,
      },
      {
        'title': '我的',
        'route': 'mine',
        'body': Mine(),
        'icon': Icons.home,
      },
    ]);

    return tabs;
  }

  @override
  void initState() {
    super.initState();

    // 冻结本会话 isRelease，避免后台配置更新改变导航结构
    final userProvider = Provider.of<UserProvider>(context, listen: false);
    sessionIsRelease = userProvider.isRelease;

    handleCurrentIndex();
    initTools();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      appPageStore.saveController(pageController);

      // if (AppConfig.showJhDebugBtn) {
      //   jhDebug.showDebugBtn(); // jhDebug 调试按钮
      // }

      /// 调试阶段，直接跳过此组件
      if (AppConfig.notSplash &&
          AppConfig.directPageName.isNotEmpty &&
          AppConfig.directPageName != RouteName.appMain) {
        Navigator.pushNamed(context, AppConfig.directPageName);
      }
    });
  }

  @override
  void dispose() {
    pageController.dispose();
    FocusScope.of(context).requestFocus(FocusNode()); // 选择焦点，收起键盘效果
    super.dispose();
  }

  /// 处理tab默认显示索引
  handleCurrentIndex() {
    if (widget.params != null) {
      // 默认加载页面
      if ((widget.params["pageId"] ?? 0) as int >= appBottomBar.length) {
        currentIndex = (appBottomBar.length - 1);
      } else {
        currentIndex = widget.params['pageId'] as int;
      }
    }

    // 初始化tab控制器
    pageController = PageController(initialPage: currentIndex, keepPage: true);
  }

  /// 初始化第三方插件插件
  initTools() {
    // jhDebug插件初始化
    jhDebug.init(
      context: context,
      btnTitle1: '开发',
      btnTap1: () {
        // AppConfig.host = appEnv.baseUrl;
      },
      btnTitle2: '调试',
      btnTap2: () {},
      btnTitle3: '生产',
      btnTap3: () {
        // AppConfig.host = appEnv.baseUrl;
      },
    );
  }

  /// 实现PageViewListenerMixin类上的方法，供页面埋点使用
  @override
  PageViewMixinData initPageViewListener() {
    return PageViewMixinData(
      controller: pageController,
      tabsData: appBottomBar.map((data) => data['route'] as String).toList(),
    );
  }

  @override
  void didPopNext() {
    super.didPopNext();
  }

  @override
  // ignore: unnecessary_overrides
  void didPop() {
    super.didPop();
  }

  @override
  // ignore: unnecessary_overrides
  void didPush() {
    super.didPush();
  }

  @override
  // ignore: unnecessary_overrides
  void didPushNext() {
    super.didPushNext();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    appPageStore = Provider.of<GlobalStore>(context);

    return _scaffoldBody();
  }

  /// 页面Scaffold层组件
  Widget _scaffoldBody() {
    return Scaffold(
      body: Stack(
        alignment: Alignment.bottomCenter,
        children: <Widget>[
          PageView(
            controller: pageController,
            physics: physicsFlag ? const NeverScrollableScrollPhysics() : null,
            children: bodyWidget(), // tab页面主体
            // 监听滑动
            onPageChanged: (index) {
              setState(() {
                currentIndex = index;
              });
            },
          ),
          const Positioned(
            bottom: 30,
            child: ExitAppInterceptor(),
          ),
        ],
      ),

      // 底部栏
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        currentIndex: currentIndex, // 当前页
        elevation: 5.0,
        selectedFontSize: 14.sp, // 选中的字体大小
        unselectedFontSize: 14.sp, // 未选中的字体大小
        selectedLabelStyle: const TextStyle(
          fontWeight: FontWeight.bold,
          color: Colors.black,
        ),
        unselectedLabelStyle: const TextStyle(
          fontWeight: FontWeight.normal,
          color: Colors.grey,
        ),
        selectedItemColor: Colors.black, // 选中项的颜色
        unselectedItemColor: Colors.grey, // 未选中项的颜色
        onTap: (int idx) async {
          // 按路由名判断需要登录的页面，避免索引变动带来的问题
          final routeName = appBottomBar[idx]['route'] as String;
          final requiresLogin = routeName == 'material' || routeName == 'order';
          if (requiresLogin) {
            await TokenManager.loginAndWait(
              onLoginSuccess: () async {
                // 登录成功后切换tab
                setState(() {
                  currentIndex = idx;
                });
                pageController.jumpToPage(idx);
              },
              onLoginFailed: () async {
                // 登录失败，不进行tab切换
                print('登录失败，无法访问该页面');
              },
            );
          } else {
            // 其他页面直接切换
            setState(() {
              currentIndex = idx;
            });
            pageController.jumpToPage(idx);
          }
        },
        items: _generateBottomBars(), // 底部菜单导航
      ),
    );
  }

  /// tab视图内容区域
  List<Widget> bodyWidget() {
    try {
      return appBottomBar
          .map((itemData) => itemData['body'] as Widget)
          .toList();
    } catch (e) {
      throw Exception('appBottomBar变量缺少body参数，errorMsg:$e');
    }
  }

  /// 生成底部菜单导航
  List<BottomNavigationBarItem> _generateBottomBars() {
    try {
      return appBottomBar.asMap().entries.map<BottomNavigationBarItem>((entry) {
        int index = entry.key;
        Map<String, dynamic> itemData = entry.value;


        return BottomNavigationBarItem(
          icon: const SizedBox.shrink(), // 空的占位图标
          label: itemData['title'] as String,
        );
      }).toList();
    } catch (e) {
      throw Exception('appBottomBar数据缺少参数、或字段类型不匹配, errorMsg:$e');
    }
  }
}
