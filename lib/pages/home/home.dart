import 'package:flutter/material.dart';
import 'dart:io';
import 'package:flutter/services.dart';
import 'dart:ui';
import 'dart:async';
import 'package:flutter_module/pages/home/components/home-card-hot.dart';
import 'package:flutter_module/pages/home/components/hot-video-popup.dart';
import 'package:flutter_module/pages/home/components/tools-section.dart';
import 'package:flutter_module/pages/home/components/header_background_carousel.dart';
import 'package:flutter_module/utils/tool/resolve_cdn.dart';
import 'package:provider/provider.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../../utils/tool/file_picker_util.dart';
import './components/tabs-search.dart';
import './components/home-card-goods.dart';
import '../../../services/common_service.dart';
import '../../../services/vip.dart';
import './components/home-card-video.dart';
import '../../../components/page_loding/page_loding.dart';
import '../../provider/user_provider.dart';
import '../../../utils/native_bridge.dart';
import '../../../config/app_env.dart';
import 'package:flutter_module/components/cx-components-ui/cx-vip-more/cx-vip-more.dart';
import '../../utils/tool/cx_tools.dart';
import 'package:flutter_module/utils/track_event.dart';
import '../../../../routes/route_name.dart';
import '../../../components/skeleton/skeleton_loading.dart';
import './components/home_dialog_manager.dart';
import '../../pages/login/service/login_manager.dart';
import 'package:flutter_module/pages/vip/buy_vip_sheet.dart';
import 'package:flutter_module/utils/event_bus.dart';

/// 首页组件 - 主要负责展示商品榜、视频榜、热点榜等内容
class Home extends StatefulWidget {
  /// 传递给首页的参数
  final dynamic params;

  /// Tab切换回调函数
  final Function(int)? onTabChange;

  const Home({super.key, this.params, this.onTabChange});

  @override
  State<Home> createState() => HomeState();
}

/// 首页状态管理类
/// 负责管理首页的所有状态和业务逻辑，包括数据加载、用户状态管理、UI交互等
class HomeState extends State<Home>
    with WidgetsBindingObserver, TickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  
  @override
  bool get wantKeepAlive => true;
  /// 显示热门视频底部弹窗
  void showHotVideoBottomSheet(String productId) {
    _hotVideoPopupKey.currentState?.showBottomSheet({
      'search_str': productId,
    }, false);
  }
  // ===========================================
  // 状态保持和基础配置
  // ===========================================

  // ===========================================
  // 控制器和全局状态
  // ===========================================

  /// 用户状态提供者
  late UserProvider _userProvider;

  /// 焦点节点 - 用于响应空白处的焦点
  final FocusNode _blankNode = FocusNode();

  /// 滚动控制器
  final ScrollController _scrollController = ScrollController();

  /// 当前激活的标签页索引
  final ValueNotifier<int> _currentTabs = ValueNotifier<int>(0);

  /// 热门视频弹窗的全局key
  final GlobalKey<HotVideoPopupState> _hotVideoPopupKey = GlobalKey();

  /// 防抖控制器
  final CxDebouncer _debouncer = CxDebouncer(milliseconds: 300);

  // ===========================================
  // 动画控制器
  // ===========================================

  /// 滚动到顶部按钮动画控制器
  /// 用于控制滚动到顶部按钮的显示/隐藏动画
  late AnimationController _scrollToTopAnimationController;

  /// 滚动到顶部按钮动画
  /// 控制按钮透明度和缩放效果
  late Animation<double> _scrollToTopAnimation;

  /// 滚动到顶部按钮是否可见
  /// 当滚动距离超过阈值时显示按钮
  bool _isScrollToTopVisible = false;

  // ===========================================
  // 数据状态
  // ===========================================

  /// 用户VIP信息
  Map<String, dynamic> _userVip = {};

  /// 是否显示登录提示
  bool _isShowLogin = false;

  /// 是否显示VIP提示
  bool _isShowNoVip = false;

  /// 分页信息
  final PaginationState _paginationState = PaginationState();

  /// 列表数据
  final ListsData _listsData = ListsData();

  /// 搜索参数
  Map<String, dynamic> _searchParams = {};

  late StreamSubscription<dynamic> _vipApiSubscription;

  // ===========================================
  // 生命周期管理
  // ===========================================

  @override
  void initState() {
    super.initState();
    _initializeComponent();
    // 添加 EventBus 监听器
    _vipApiSubscription = EventBus().on<dynamic>('updateVipApi', (event) {
      _refreshVipInfo();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _setupUserProvider();
  }

  @override
  void dispose() {
    _cleanupResources();
    _vipApiSubscription.cancel(); // 取消 EventBus 订阅
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) async {
    super.didChangeAppLifecycleState(state);
    // 调用 HomeDialogManager 的生命周期方法
    final dialogManager = HomeDialogManager.instance;
    if (dialogManager != null) {
      dialogManager.didChangeAppLifecycleState(state);
    }
  }

  /// 初始化组件
  void _initializeComponent() {
    // 注册生命周期观察者，用于监听应用前后台切换
    WidgetsBinding.instance.addObserver(this);
    _scrollController.addListener(_scrollListener);
    _initializeAnimations();
    // 页面初始化时加载数据
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadCurrentTabData();
    });
  }

  /// 初始化动画控制器
  void _initializeAnimations() {
    // 滚动到顶部按钮动画控制器
    _scrollToTopAnimationController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );

    // 滚动到顶部按钮动画
    _scrollToTopAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _scrollToTopAnimationController,
        curve: Curves.easeInOut,
      ),
    );
  }

  /// 设置用户状态提供者
  void _setupUserProvider() {
    _userProvider = Provider.of<UserProvider>(context, listen: false);
    _userProvider.addListener(_onUserStateChanged);
    _refreshVipInfo();
  }

  /// 清理资源
  void _cleanupResources() {
    WidgetsBinding.instance.removeObserver(this);
    _debouncer.dispose();
    _scrollController.dispose();
    _scrollToTopAnimationController.dispose();
    // 安全地移除监听器，避免在Provider已经disposed后调用
    try {
      _userProvider.removeListener(_onUserStateChanged);
    } catch (e) {
      // 如果Provider已经disposed，忽略错误
      debugPrint('UserProvider already disposed: $e');
    }
    _blankNode.dispose();
  }

  // ===========================================
  // 用户状态管理
  // ===========================================

  /// 用户状态变化处理
  void _onUserStateChanged() {
    // 检查UserProvider是否已经disposed
    if (!mounted) return;

    _debouncer.run(() {
      try {
        if (_userProvider.isLoggedIn) {
          _isShowLogin = false;
        }
        _refreshData();
      } catch (e) {
        debugPrint('Error in _onUserStateChanged: $e');
      }
    });
  }

  /// 刷新VIP信息
  void _refreshVipInfo() {
    if (!mounted) return;

    try {
      if (_userProvider.isLoggedIn) {
        _getVipInfo();
      }
    } catch (e) {
      debugPrint('Error in _refreshVipInfo: $e');
    }
  }

  /// 重置VIP信息 - 对外公开的方法，供app_main.dart调用
  void getResetVip() {
    _refreshVipInfo();
  }

  /// 获取VIP信息
  void _getVipInfo() async {
    try {
      final res = await getUserVip();
      setState(() {
        _userVip = res as Map<String, dynamic>;
        if (_userVip.containsKey('free') && !_userVip['free']) {
          _isShowNoVip = false;
        }
      });
    } catch (e) {
      debugPrint('Error getting VIP info: $e');
    }
  }

  // ===========================================
  // 导航和路由管理
  // ===========================================

  // ===========================================
  // 滚动控制
  // ===========================================

  /// 滚动监听器
  /// 负责处理滚动事件，包括滚动到顶部按钮的显示/隐藏以及分页加载
  void _scrollListener() {
    if (!mounted) return;

    // 控制滚动到顶部按钮的显示/隐藏
    final double currentOffset = _scrollController.offset;
    final bool shouldShow = currentOffset > 500.h;

    if (shouldShow != _isScrollToTopVisible) {
      setState(() {
        _isScrollToTopVisible = shouldShow;
      });

      // 启动动画
      if (shouldShow) {
        _scrollToTopAnimationController.forward();
      } else {
        _scrollToTopAnimationController.reverse();
      }
    }

    // 检查是否需要加载更多数据 - 防抖处理
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 100.h) {
      if (!_paginationState.isLoading && _paginationState.hasMore && mounted) {
        _loadMore();
      }
    }
  }

  /// 滚动到顶部
  /// 提供流畅的滚动到顶部动画效果，包括触觉反馈
  void _scrollToTop() {
    if (!mounted) return;

    // 触觉反馈
    HapticFeedback.lightImpact();

    // 播放按钮点击动画
    _scrollToTopAnimationController.forward().then((_) {
      if (mounted) {
        _scrollToTopAnimationController.reverse();
      }
    });

    // 执行滚动到顶部 - 根据当前位置调整动画时长
    final double currentOffset = _scrollController.offset;
    final int duration = (currentOffset / 1000).clamp(500, 1500).toInt();

    _scrollController.animateTo(
      0,
      duration: Duration(milliseconds: duration),
      curve: Curves.easeOutCubic,
    );
  }

  // ===========================================
  // 数据加载管理
  // ===========================================

  /// 根据当前标签页加载对应数据
  Future<void> _loadCurrentTabData() async {
    switch (_currentTabs.value) {
      case 0:
        await _loadGoodsData();
        break;
      case 1:
        await _loadVideoData();
        break;
      case 2:
        await _loadHotData();
        break;
    }
  }

  /// 加载更多数据
  Future<void> _loadMore() async {
    if (_paginationState.isLoading || !_paginationState.hasMore) return;
    await _loadCurrentTabData();
  }

  /// 刷新数据
  Future<void> _refreshData() async {
    if (!mounted) return;

    try {
      if (_userProvider.isLoggedIn) {
        _getVipInfo();
      }
    } catch (e) {
      debugPrint('Error checking user login status: $e');
    }

    _resetDataState();
    await _loadCurrentTabData();
  }

  /// 重置数据状态
  void _resetDataState() {
    setState(() {
      _isShowLogin = false;
      _isShowNoVip = false;
      _paginationState.reset();
      _listsData.clear();
    });
  }

  /// 设置加载状态
  void _setLoadingState(bool isLoading) {
    setState(() {
      _paginationState.isLoading = isLoading;
    });
  }

  // ===========================================
  // API数据获取
  // ===========================================

  /// 获取商品数据
  Future<void> _loadGoodsData() async {
    if (_paginationState.isLoading) return;

    _setLoadingState(true);

    try {
      final res = await productRank({
        'need_recommend_reason': 1,
        'rank_type': 9, // 默认综合排行
        'need_material': 1,
        'page': _paginationState.currentPage,
        'size': 10,
        ..._searchParams,
      });

      final dynamic list = res is Map ? res['list'] : null;

      // 检查登录和会员状态
      if (_checkLoginAndVipStatus()) return;

      if (list != null) {
        _updateGoodsList(list);
      }
    } catch (e) {
      debugPrint('Error loading goods data: $e');
    } finally {
      _setLoadingState(false);
    }
  }

  /// 获取视频数据
  Future<void> _loadVideoData() async {
    if (_paginationState.isLoading) return;

    _setLoadingState(true);

    try {
      final res = await getMaterialList({
        'search_str': '',
        'sort': 'product_volume',
        'order_by': 'desc',
        'time': '24h',
        'page': _paginationState.currentPage,
        'size': 10,
        'need_material': 1,
        ..._searchParams,
      });

      final dynamic list = res is Map ? res['data']['list'] : null;

      // 检查登录和会员状态
      if (_checkLoginAndVipStatus()) return;

      if (list != null) {
        _updateVideoList(list);
      }
    } catch (e) {
      debugPrint('Error loading video data: $e');
    } finally {
      _setLoadingState(false);
    }
  }

  /// 获取热点数据
  Future<void> _loadHotData() async {
    if (_paginationState.isLoading) return;

    _setLoadingState(true);

    try {
      final res = await getHotApiList({
        'category_id': '-1',
        'rank_type': '1',
        'type': '3',
        'page': _paginationState.currentPage.toString(),
        'size': '10',
        ..._searchParams,
      });

      final dynamic list = res is Map ? res['data'] : null;

      // 检查登录和会员状态
      if (_checkLoginAndVipStatus()) return;

      if (list != null) {
        _updateHotList(list);
      }
    } catch (e) {
      debugPrint('Error loading hot data: $e');
    } finally {
      _setLoadingState(false);
    }
  }

  /// 更新商品列表数据
  void _updateGoodsList(List<dynamic> list) {
    setState(() {
      if (_paginationState.currentPage == 1) {
        _listsData.goodsList = list;
      } else {
        _listsData.goodsList.addAll(list);
      }
      _paginationState.updatePage(list.length >= 10);
    });
  }

  /// 更新视频列表数据
  void _updateVideoList(List<dynamic> list) {
    setState(() {
      if (_paginationState.currentPage == 1) {
        _listsData.videoList = list;
      } else {
        _listsData.videoList.addAll(list);
      }
      _paginationState.updatePage(list.length >= 10);
    });
  }

  /// 更新热点列表数据
  void _updateHotList(List<dynamic> list) {
    setState(() {
      if (_paginationState.currentPage == 1) {
        _listsData.hotList = list;
      } else {
        _listsData.hotList.addAll(list);
      }
      _paginationState.updatePage(list.length >= 10);
    });
  }

  /// 检查登录和会员状态
  bool _checkLoginAndVipStatus() {
    if (!mounted) return false;

    try {
      // 未登录且不是第一页，显示登录提示
      if (!_userProvider.isLoggedIn && _paginationState.currentPage == 2) {
        setState(() {
          _isShowLogin = true;
          _paginationState.isLoading = false;
          _paginationState.hasMore = false;
        });
        return true;
      }
      // 免费用户且不是第一页，显示会员提示
      // else if (_userVip.containsKey('free') &&
      //     _userVip['free'] &&
      //     _paginationState.currentPage != 1) {
      //   setState(() {
      //     _isShowNoVip = true;
      //     _paginationState.isLoading = false;
      //     _paginationState.hasMore = false;
      //   });
      //   return true;
      // }
    } catch (e) {
      debugPrint('Error checking login and VIP status: $e');
    }
    return false;
  }

  /// 检查当前标签页数据是否为空
  bool _isDataEmpty(int currentTab) {
    switch (currentTab) {
      case 0:
        return _listsData.goodsList.isEmpty;
      case 1:
        return _listsData.videoList.isEmpty;
      case 2:
        return _listsData.hotList.isEmpty;
      default:
        return true;
    }
  }

  // ===========================================
  // UI交互处理
  // ===========================================

  /// 处理商品类型变更
  void _handleGoodsTypeChange(Map<String, dynamic> params) {
    _searchParams = params;
    _refreshData();
  }

  /// 处理视频类型变更
  void _handleVideoTypeChange(Map<String, dynamic> params) {
    _searchParams = params;
    _refreshData();
  }

  /// 处理热点类型变更
  void _handleHotTypeChange(Map<String, dynamic> params) {
    _searchParams = params;
    _refreshData();
  }

  /// 关闭键盘
  void _dismissKeyboard() {
    FocusScope.of(context).requestFocus(_blankNode);
  }

  /// 打开热门视频弹窗
  void _openHotVideoPopup(dynamic goods) {
    if (!mounted) return;

    // try {
    //   if (!_userProvider.isLoggedIn) {
    //     NativeBridge.openUserLogin();
    //     return;
    //   }
    // } catch (e) {
    //   debugPrint('Error checking login status in _openHotVideoPopup: $e');
    //   return;
    // }

    _hotVideoPopupKey.currentState?.showBottomSheet({
      'search_str': goods['product_id_str'],
    }, false);
  }

  /// 立即选择按钮点击处理
  void _onNowButtonTap(context) async {
    // await getAppVersion();
    TrackEvent.report('Home', 'Click', 'NowSelect', '', '{}');

    // 跳转到剪辑页面
    Navigator.pushNamed(context, RouteName.clipPages);
  }

  /// 需要认证的操作包装器
  Future<void> _requireAuthentication(VoidCallback onAuthenticated) async {
    if (!mounted) return;

    try {
      if (_userProvider.isLoggedIn) {
        onAuthenticated();
      } else {
        NativeBridge.openUserLogin();
      }
    } catch (e) {
      debugPrint('Error checking authentication: $e');
      NativeBridge.openUserLogin();
    }
  }

  /// 跳转到数字人页面
  void _navigateToDigitalPeople() async {
    TrackEvent.report('Home', 'Click', 'CutDigitalHuman', '', '{}');
    await _requireAuthentication(() async {
      if (_userVip['free']) {
        await BuyVipSheet.show(
          context,
          onClose: () async {
            print('关闭会员弹窗');
            _getVipInfo();
          },
          onOk: () {
            print('打开会员弹窗成功');
          },
        );
        return;
      }
      Navigator.pushNamed(
        context,
        RouteName.h5RoutePage,
        arguments: {
          'url': '${AppEnv.h5BaseUrl}/h5/kj/digital-people?is_navi=0',
        },
      );
    });
  }

  /// 跳转到搜索页面
  void _navigateToSearch() async {
    await _requireAuthentication(() {
      Navigator.pushNamed(
        context,
        RouteName.searchPage,
        arguments: {'keyword': ''},
      );
    });
  }

  // ===========================================
  // 主UI构建
  // ===========================================

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return HomeDialogManager(
      child: Scaffold(
        extendBodyBehindAppBar: true,
        backgroundColor: Color(0xFFF6F6F6),
        body: GestureDetector(
          onTap: _dismissKeyboard,
          child: Stack(
            children: [
              _buildMainContent(),
              HotVideoPopup(key: _hotVideoPopupKey, context: context),
              // 滚动到顶部按钮
              _buildScrollToTopButton(),
            ],
          ),
        ),
      ),
    );
  }

  /// 构建主内容区域
  Widget _buildMainContent() {
    return Stack(
      children: [
        _buildScrollableContent(),
        if (_isShowNoVip) CxVipMore(),
        if (_isShowLogin) _buildLoginPrompt(),
      ],
    );
  }

  /// 构建滚动到顶部按钮
  Widget _buildScrollToTopButton() {
    return AnimatedBuilder(
      animation: _scrollToTopAnimation,
      builder: (context, child) {
        return Positioned(
          bottom: 100.h + MediaQuery.of(context).padding.bottom,
          right: 16.w,
          child: AnimatedOpacity(
            opacity: _isScrollToTopVisible ? 1.0 : 0.0,
            duration: Duration(milliseconds: 300),
            child: AnimatedScale(
              scale: _isScrollToTopVisible ? 1.0 : 0.0,
              duration: Duration(milliseconds: 300),
              child: GestureDetector(
                onTap: _scrollToTop,
                child: Container(
                  width: 44.w,
                  height: 44.w,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(22.w),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.1),
                        blurRadius: 8,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.keyboard_arrow_up,
                    color: Color(0xFF333333),
                    size: 24.w,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// 构建可滚动内容区域
  Widget _buildScrollableContent() {
    // 创建TabsSearch组件
    final tabsSearch = TabsSearch(
      onGoodsTypeChange: _handleGoodsTypeChange,
      onVideoTypeChange: _handleVideoTypeChange,
      onHotTypeChange: _handleHotTypeChange,
      currentTabs: _currentTabs,
      onScrollToTop: _scrollToTop,
    );

    return Stack(
      children: [
        // 背景图片
        _buildBackgroundImage(),
        // 主要内容
        RefreshIndicator(
          onRefresh: _refreshData,
          child: CustomScrollView(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              _buildHeaderCard(),
              _buildToolsSection(),
              SliverPersistentHeader(
                delegate: StickyTabsSearchDelegate(
                  child: tabsSearch,
                  onScrollToTop: _scrollToTop,
                ),
                pinned: true,
              ),
              _buildTabContent(),
            ],
          ),
        ),
      ],
    );
  }

  /// 构建背景图片
  Widget _buildBackgroundImage() {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      bottom: 0,
      child: Image.network(
        resolveCDN('@cdn?19d811ea5597'),
        width: MediaQuery.of(context).size.width,
        fit: BoxFit.cover,
      ),
    );
  }

  /// 构建头部卡片
  Widget _buildHeaderCard() {
    return SliverToBoxAdapter(
      child: Container(
        width: double.infinity,
        height: 375.h,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // 背景图片
            _buildHeaderBackground(),
            // 搜索框
            _buildHeaderSearchBox(),
            // 功能按钮组
            _buildHeaderButtons(),
            // 装饰图片
            _buildHeaderDecoration(),
            // 功能入口
            _buildHeaderFeatureEntry(),
          ],
        ),
      ),
    );
  }

  /// 构建头部背景轮播图
  Widget _buildHeaderBackground() {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      bottom: 0,
      child: HeaderBackgroundCarousel(),
    );
  }

  /// 构建头部装饰
  Widget _buildHeaderDecoration() {
    return Positioned(
      top: 312.h,
      left: 0,
      right: 0,
      bottom: 0,
      child: Image.network(
        resolveCDN('@cdn?73faf3785ca1'),
        width: double.infinity,
        height: 65.h,
        fit: BoxFit.cover,
      ),
    );
  }

  /// 构建头部搜索框
  Widget _buildHeaderSearchBox() {
    return Positioned(
        top: 54.h,
        left: 12.w,
        right: 12.w, // 添加右边距，防止溢出
        child: Container(
          width: 120.w,
          alignment: Alignment.centerLeft,
          child: GestureDetector(
            onTap: _navigateToSearch,
            child: Container(
              height: 28.h,
              padding: EdgeInsets.fromLTRB(12, 4, 12, 4),
              decoration: BoxDecoration(
                color: Color.fromRGBO(255, 255, 255, 0.60),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min, // 让Row自适应内容大小
                children: [
                  Image.network(
                    resolveCDN('@cdn?6f82d96ead66'),
                    width: 14.w,
                    height: 14.h,
                  ),
                  SizedBox(width: 4.w),
                  Flexible(
                    // 让文本可以自适应
                    child: Text(
                      '搜索商品/视频',
                      style: TextStyle(
                        color: Color(0xFF86909C),
                        fontSize: 12.sp,
                        fontWeight: FontWeight.w400,
                      ),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ));
  }

  /// 构建头部按钮区域
  Widget _buildHeaderButtons() {
    return Positioned(
      bottom: 76.h,
      left: 0,
      right: 0,
      child: Center(child: _buildQuickClipButton()),
    );
  }

  /// 构建一键快剪按钮
  Widget _buildQuickClipButton() {
    return SizedBox(
      width: 354.w,
      height: 84.h,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: _buildButtonGradientBackground(_buildButtonInteractionLayer()),
      ),
    );
  }

  /// 构建按钮背景
  /// 使用背景图片替代复杂的多层渐变，提升性能和维护性
  /// 包含错误处理和降级方案
  Widget _buildButtonGradientBackground(Widget child) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        // 降级背景色，当图片加载失败时显示
        color: const Color(0xFF17171A),
        image: DecorationImage(
          image: NetworkImage(resolveCDN('@cdn?42d8648d0c54')),
          fit: BoxFit.cover,
          onError: (exception, stackTrace) {
            // 图片加载失败时的处理
            debugPrint('按钮背景图片加载失败: $exception');
          },
        ),
      ),
      child: child,
    );
  }

  /// 构建按钮交互层
  Widget _buildButtonInteractionLayer() {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _onNowButtonTap(context),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 16.w),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Image.network(
                resolveCDN('@cdn?aaab04dc290a'),
                width: 36.w,
                height: 36.h,
                fit: BoxFit.contain,
              ),
              SizedBox(width: 8.w),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '一键快剪',
                    style: TextStyle(
                      fontSize: 16.sp,
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    '智能生成带货短视频',
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: const Color.fromRGBO(255, 255, 255, 0.5),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 构建头部功能入口
  Widget _buildHeaderFeatureEntry() {
    return Positioned(
      bottom: -10.h,
      left: 0,
      right: 0,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 0.w, vertical: 10.h),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _buildFeatureCard(
              iconUrl: resolveCDN('@cdn?6e117dda9e5f'),
              title: 'AI数字人',
              onTap: _navigateToDigitalPeople,
            ),
            _buildFeatureCard(
              iconUrl: resolveCDN('@cdn?b82b8f4efc17'),
              title: '自由剪辑',
              onTap: () => _onGoToEditPage(context),
            ),
            _buildFeatureCard(
              iconUrl: resolveCDN('@cdn?30c42c1cf7c3'),
              title: '视频去重',
              onTap: () async {
                try {
                  TrackEvent.report('Home', 'Click', 'VideoDeduplication', '', '{}');
                  // 调用视频选择方法
                  List<String> selectedVideos = await FilePickerUtil.pickVideos(
                    maxVideos: 1, // 限制只能选择1个视频
                    maxDuration: const Duration(minutes: 10), // 限制视频最大时长为10分钟
                  );

                  if (selectedVideos.isNotEmpty) {
                    String videoPath = selectedVideos[0];
                    print('选择的视频路径: $videoPath');

                    // 将视频复制到临时目录并重命名为时间戳
                    String timestamp =
                        DateTime.now().millisecondsSinceEpoch.toString();
                    String tempPath =
                        await FilePickerUtil.copyToTempDirectory(videoPath);
                    File tempFile = File(tempPath);
                    String newPath = '${tempFile.parent.path}/$timestamp.mp4';
                    await tempFile.rename(newPath);

                    Navigator.pushNamed(
                      context,
                      '/removalp',
                      arguments: {'videoUrl': newPath},
                    );
                  } else {
                    print('未选择视频');
                  }
                } catch (e) {
                  print('选择视频失败: $e');
                  Fluttertoast.showToast(msg: '选择视频失败，请重试');
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  /// 构建功能卡片
  Widget _buildFeatureCard({
    required String iconUrl,
    required String title,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 112.w,
        height: 66.h,
        clipBehavior: Clip.hardEdge,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white, width: 1),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFDFEFFF), Colors.white],
          ),
        ),
        child: Stack(
          children: [
            // 图标
            Positioned(
              bottom: -2.h,
              right: -4.w,
              child: Image.network(
                iconUrl,
                width: 44.w,
                height: 44.h,
                fit: BoxFit.contain,
              ),
            ),
            // 标题
            Center(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 14.sp,
                  color: Color(0xFF1D2129),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建工具区域
  Widget _buildToolsSection() {
    return SliverToBoxAdapter(
      child: Container(
        padding: const EdgeInsets.only(left: 12, right: 12, top: 8),
        child: Column(children: [
          ToolsSection(
              onReset: _refreshVipInfo, onTabChange: widget.onTabChange)
        ]),
      ),
    );
  }

  /// 构建标签页内容
  Widget _buildTabContent() {
    return SliverToBoxAdapter(
      child: ValueListenableBuilder<int>(
        valueListenable: _currentTabs,
        builder: (context, currentTab, child) {
          // 检查是否为首次加载且数据为空
          bool isFirstLoading = _paginationState.isLoading &&
              _paginationState.currentPage == 1 &&
              _isDataEmpty(currentTab);

          // 首次加载时显示骨架屏
          if (isFirstLoading) {
            return _buildSkeletonContent(currentTab);
          }

          return Column(
            children: [
              if (currentTab == 0)
                HomeCardGoods(
                  goodsList: _listsData.goodsList,
                  onOpenHotVideo: _openHotVideoPopup,
                  searchParams: _searchParams,
                  isShowPaddingTop: false,
                ),
              if (currentTab == 1)
                HomeCardVideo(videoList: _listsData.videoList),
              if (currentTab == 2)
                HomeCardHot(
                  hotList: _listsData.hotList,
                  searchParams: _searchParams,
                ),
              // 分页加载时显示简单的loading指示器
              if (_paginationState.isLoading && !isFirstLoading)
                _buildLoadingContainer(),
              if (!_paginationState.hasMore && !_isDataEmpty(currentTab))
                Center(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 15.h),
                    child: Text(
                      '没有更多数据了',
                      style: TextStyle(
                        fontWeight: FontWeight.w400,
                        color: Color(0xFF666666),
                      ),
                    ),
                  ),
                ),
              if (_isShowNoVip)
                SizedBox(
                  width: double.infinity,
                  height: 88,
                )
            ],
          );
        },
      ),
    );
  }

  /// 构建骨架屏内容
  Widget _buildSkeletonContent(int currentTab) {
    return SkeletonLoading(
      isLoading: true,
      child: Container(
        color: Colors.white,
        child: Column(
          children: _buildSkeletonItems(currentTab),
        ),
      ),
    );
  }

  /// 构建骨架屏项目列表
  List<Widget> _buildSkeletonItems(int currentTab) {
    switch (currentTab) {
      case 0: // 商品榜
        return List.generate(
          6,
          (index) => GoodsCardSkeleton(
            isShowPaddingTop: index == 0,
          ),
        );
      case 1: // 视频榜
        return List.generate(
          6,
          (index) => VideoCardSkeleton(
            isShowPaddingTop: index == 0,
          ),
        );
      case 2: // 热点榜
        return List.generate(8, (index) => const HotCardSkeleton());
      default:
        return [];
    }
  }

  /// 构建加载容器
  Widget _buildLoadingContainer() {
    return Container(
      width: double.infinity,
      height: _paginationState.currentPage == 1 ? 200.h : 100.h,
      padding:
          EdgeInsets.only(bottom: _paginationState.currentPage == 1 ? 0 : 20.h),
      child: Center(child: PageLoading(text: '加载中...')),
    );
  }

  /// 构建登录提示
  Widget _buildLoginPrompt() {
    return Positioned(
      bottom: 30.h,
      left: 10.w,
      right: 10.w,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
              child: Container(
                width: double.infinity,
                height: 48.h,
                padding: EdgeInsets.fromLTRB(8.w, 0.h, 12.w, 0.h),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Color(0xFFCCD6FF), width: 1),
                  gradient: LinearGradient(
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                    colors: [
                      Color.fromRGBO(77, 168, 255, 0.1),
                      Color.fromRGBO(136, 74, 255, 0.1),
                    ],
                  ),
                ),
                child: GestureDetector(
                  onTap: () => NativeBridge.openUserLogin(),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Image.network(
                            'https://cdn-static.chanmama.com/sub-module/static-file/b/f/08b25adc9e',
                            width: 24.w,
                            height: 24.h,
                          ),
                          SizedBox(width: 6.w),
                          Text(
                            '请先登录蝉快剪，解锁更多能力',
                            style: TextStyle(
                              color: Color(0xFF1C1C1E),
                              fontSize: 12.sp,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        height: 24.h,
                        padding: EdgeInsets.symmetric(horizontal: 12.w),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(40),
                          gradient: LinearGradient(
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                            colors: [
                              Color(0xFF4DA8FF),
                              Color(0xFF884AFF),
                            ],
                          ),
                        ),
                        child: Center(
                          child: Text(
                            '立即登录',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12.sp,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // 关闭按钮
          Positioned(
            top: -4.h,
            right: -4.w,
            child: GestureDetector(
              onTap: () => setState(() => _isShowLogin = false),
              child: Image.network(
                'https://cdn-static.chanmama.com/sub-module/static-file/3/f/23e036aa29',
                width: 16.w,
                height: 16.h,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _onGoToEditPage(BuildContext context) {
    final userProvider = context.read<UserProvider>();
    if (userProvider.isLoggedIn) {
      TrackEvent.report('Home', 'Click', 'FreeCut', '', '{}');
      Navigator.pushNamed(context, '/edit');
    } else {
      LoginManager.startLogin(
        onComplete: (result) {
          if (result.success) {
          } else {
            // 登录失败处理
          }
        },
      );
    }
  }
}

// ===========================================
// 数据模型类
// ===========================================

/// 分页状态管理类
class PaginationState {
  /// 当前页码
  int currentPage = 1;

  /// 是否还有更多数据
  bool hasMore = true;

  /// 是否正在加载
  bool isLoading = false;

  /// 重置状态
  void reset() {
    currentPage = 1;
    hasMore = true;
    isLoading = false;
  }

  /// 更新页码
  void updatePage(bool hasMoreData) {
    hasMore = hasMoreData;
    currentPage++;
  }
}

/// 列表数据管理类
class ListsData {
  /// 商品列表
  List<dynamic> goodsList = [];

  /// 视频列表
  List<dynamic> videoList = [];

  /// 热点列表
  List<dynamic> hotList = [];

  /// 清空所有数据
  void clear() {
    goodsList.clear();
    videoList.clear();
    hotList.clear();
  }
}
