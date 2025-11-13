import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:ui';
import 'dart:io' show Platform;
import 'package:provider/provider.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

// 组件导入
import './components/home-card-goods.dart';
import './components/home-card-video.dart';
import './components/hot-video-popup.dart';
import '../../../components/page_loding/page_loding.dart';
import '../../../components/skeleton/skeleton_loading.dart';
import 'package:flutter_module/components/cx-components-ui/cx-vip-more/cx-vip-more.dart';

// 服务和工具导入
import '../../../services/common_service.dart';
import '../../../services/vip.dart';
import '../../provider/user_provider.dart';
import '../../../utils/native_bridge.dart';
import '../../../utils/tool/resolve_cdn.dart';
import '../../../utils/tool/cx_tools.dart';
import '../../../routes/route_name.dart';
import './components/filter-goods.dart';
import './components/filter-video.dart';

/// 首页常量配置
class _ClipPagesConstants {
  /// 分页大小
  static const int pageSize = 10;

  /// 滚动到顶部按钮显示阈值
  static const double scrollThreshold = 500.0;

  /// 分页加载触发距离
  static const double loadMoreThreshold = 100.0;

  /// 防抖延迟时间（毫秒）
  static const int debounceDelay = 1000;

  /// 动画持续时间（毫秒）
  static const int animationDuration = 300;

  /// 滚动到顶部按钮尺寸
  static const double scrollButtonSize = 44.0;

  /// 滚动到顶部按钮右边距
  static const double scrollButtonRightMargin = 16.0;

  /// 滚动到顶部按钮底部边距
  static const double scrollButtonBottomMargin = 100.0;
}

/// 首页组件 - 主要负责展示剪爆品、剪同款等内容
///
/// 功能特性：
/// - 支持两种榜单类型：剪爆品、剪同款
/// - 分页加载和下拉刷新
/// - 用户登录状态和VIP状态管理
/// - 新的头部导航和搜索功能
/// - 滚动到顶部功能
class ClipPagesPage extends StatefulWidget {
  /// 传递给首页的参数
  final dynamic params;

  const ClipPagesPage({super.key, this.params});

  @override
  State<ClipPagesPage> createState() => ClipPagesPageState();
}

/// 首页状态管理类
///
/// 负责管理首页的所有状态和业务逻辑，包括：
/// - 数据加载和分页管理
/// - 用户状态和VIP状态管理
/// - UI交互和动画控制
/// - 滚动监听和导航处理
class ClipPagesPageState extends State<ClipPagesPage>
    with
        AutomaticKeepAliveClientMixin,
        WidgetsBindingObserver,
        TickerProviderStateMixin {
  // ===========================================
  // 状态保持和基础配置
  // ===========================================

  @override
  bool get wantKeepAlive => true;

  // ===========================================
  // 控制器和全局状态
  // ===========================================

  /// 用户状态提供者
  late UserProvider _userProvider;

  /// 焦点节点 - 用于响应空白处的焦点
  final FocusNode _blankNode = FocusNode();

  /// 滚动控制器 - 剪爆品页面
  final ScrollController _goodsScrollController = ScrollController();

  /// 滚动控制器 - 剪同款页面
  final ScrollController _videoScrollController = ScrollController();

  /// 当前活跃的滚动控制器
  ScrollController get _currentScrollController {
    return _currentTabs.value == 0
        ? _goodsScrollController
        : _videoScrollController;
  }

  /// 页面控制器 - 用于控制左右滑动切换
  final PageController _pageController = PageController();

  /// 当前激活的标签页索引 (0: 剪爆品, 1: 剪同款)
  final ValueNotifier<int> _currentTabs = ValueNotifier<int>(0);

  /// 热门视频弹窗的全局key
  final GlobalKey<HotVideoPopupState> _hotVideoPopupKey = GlobalKey();

  /// 防抖控制器
  final CxDebouncer _debouncer = CxDebouncer(
    milliseconds: _ClipPagesConstants.debounceDelay,
  );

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

  // ===========================================
  // 生命周期管理
  // ===========================================

  @override
  void initState() {
    super.initState();
    _initializeComponent();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _setupUserProvider();
  }

  @override
  void didUpdateWidget(ClipPagesPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 避免不必要的重新加载，只在真正需要时才刷新
  }

  @override
  void dispose() {
    _cleanupResources();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) async {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      await _handleAppResumed();
    }
  }

  /// 初始化组件
  void _initializeComponent() {
    if (Platform.isIOS) {
      WidgetsBinding.instance.addObserver(this);
    }
    _goodsScrollController.addListener(_scrollListener);
    _videoScrollController.addListener(_scrollListener);
    _initializeAnimations();
    _handlePageNavigation();
  }

  /// 初始化动画控制器
  void _initializeAnimations() {
    // 滚动到顶部按钮动画控制器
    _scrollToTopAnimationController = AnimationController(
      duration: const Duration(
        milliseconds: _ClipPagesConstants.animationDuration,
      ),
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
    // 只在数据为空时才加载数据，避免页面返回时的闪烁
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_isDataEmpty(_currentTabs.value)) {
        _refreshData();
      }
    });
  }

  /// 清理资源
  void _cleanupResources() {
    WidgetsBinding.instance.removeObserver(this);
    _debouncer.dispose();
    _goodsScrollController.dispose();
    _videoScrollController.dispose();
    _pageController.dispose();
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

  /// 处理应用恢复状态
  Future<void> _handleAppResumed() async {
    final String? currentRoute = _getCurrentTopRoute();
    _handlePageNavigation();

    if (currentRoute == '/h5_route_page') {
      return;
    }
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

  /// 处理页面导航
  void _handlePageNavigation() async {
    if (!Platform.isIOS) return;

    try {
      final String res = await NativeBridge.isNavigateToFlutter();
      if (res.isNotEmpty) {
        if (!mounted) return;

        try {
          if (!_userProvider.isLoggedIn) {
            NativeBridge.openUserLogin();
            return;
          }
        } catch (e) {
          debugPrint('Error checking login status: $e');
          return;
        }

        Navigator.of(
          context,
        ).pushNamed('/h5_route_page', arguments: {'url': res});
      }
    } catch (e) {
      debugPrint('Error handling page navigation: $e');
    }
  }

  // ===========================================
  // 滚动控制
  // ===========================================

  /// 滚动监听器
  /// 负责处理滚动事件，包括滚动到顶部按钮的显示/隐藏以及分页加载
  void _scrollListener() {
    final ScrollController currentController = _currentScrollController;
    if (!mounted || !currentController.hasClients) return;

    final double currentOffset = currentController.offset;

    // 控制滚动到顶部按钮的显示/隐藏
    final bool shouldShow =
        currentOffset > _ClipPagesConstants.scrollThreshold.h;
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
    if (currentOffset >=
            currentController.position.maxScrollExtent -
                _ClipPagesConstants.loadMoreThreshold.h &&
        !_paginationState.isLoading &&
        _paginationState.hasMore) {
      _loadMore();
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
    final ScrollController currentController = _currentScrollController;
    final double currentOffset = currentController.offset;
    final int duration = (currentOffset / 1000).clamp(500, 1500).toInt();

    currentController.animateTo(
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

  /// 带骨架屏的刷新数据（用于筛选器变更）
  Future<void> _refreshDataWithSkeleton() async {
    if (!mounted) return;

    try {
      if (_userProvider.isLoggedIn) {
        _getVipInfo();
      }
    } catch (e) {
      debugPrint('Error checking user login status: $e');
    }

    _resetDataStateWithSkeleton();
    await _loadCurrentTabData();
  }

  /// 重置数据状态（带骨架屏显示）
  void _resetDataStateWithSkeleton() {
    setState(() {
      _isShowLogin = false;
      _isShowNoVip = false;
      _paginationState.reset();
      _paginationState.isLoading = true; // 设置为加载状态以显示骨架屏
      _listsData.clearAll();
    });
  }

  /// 重置数据状态
  /// 清空分页状态和所有榜单数据
  void _resetDataState() {
    setState(() {
      _isShowLogin = false;
      _isShowNoVip = false;
      _paginationState.reset();
      _listsData.clearAll();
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
    if (_paginationState.isLoading && _paginationState.currentPage > 1) {
      return;
    }

    _setLoadingState(true);

    try {
      // 构建请求参数，优先使用筛选器参数
      final Map<String, dynamic> requestParams = {
        'need_recommend_reason': 1,
        'rank_type': 9, // 默认值综合
        'need_material': 1, // 默认值
        'page': _paginationState.currentPage,
        'size': 10,
      };

      // 合并筛选器参数，筛选器参数会覆盖默认值
      requestParams.addAll(_searchParams);

      final res = await productRank(requestParams);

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
    if (_paginationState.isLoading && _paginationState.currentPage > 1) {
      return;
    }

    _setLoadingState(true);

    try {
      // 构建请求参数，优先使用筛选器参数
      final Map<String, dynamic> requestParams = {
        'search_str': '',
        'sort': 'product_volume',
        'order_by': 'desc',
        'time': '24h', // 默认值
        'page': _paginationState.currentPage,
        'size': 10,
        'need_material': 1, // 默认值
      };

      // 合并筛选器参数，筛选器参数会覆盖默认值
      requestParams.addAll(_searchParams);

      final res = await getMaterialList(requestParams);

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

  /// 检查登录和会员状态
  bool _checkLoginAndVipStatus() {
    if (!mounted) return false;

    try {
      // 未登录且不是第一页，显示登录提示
      if (!_userProvider.isLoggedIn && _paginationState.currentPage == 2) {
        setState(() {
          _isShowLogin = true;
          _paginationState.isLoading = false;
          // 不要设置hasMore为false，保持分页功能可用
          // _paginationState.hasMore = false;
        });
        return true;
      }
      // 免费用户且不是第一页，显示会员提示
      else if (_userVip.containsKey('free') &&
          _userVip['free'] &&
          _paginationState.currentPage != 1) {
        setState(() {
          _isShowNoVip = true;
          _paginationState.isLoading = false;
          // 不要设置hasMore为false，保持分页功能可用
          // _paginationState.hasMore = false;
        });
        return true;
      }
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
    _refreshDataWithSkeleton();
  }

  /// 关闭键盘
  void _dismissKeyboard() {
    FocusScope.of(context).requestFocus(_blankNode);
  }

  /// 打开热门视频弹窗
  void _openHotVideoPopup(dynamic goods) {
    if (!mounted) return;

    try {
      if (!_userProvider.isLoggedIn) {
        NativeBridge.openUserLogin();
        return;
      }
    } catch (e) {
      debugPrint('Error checking login status in _openHotVideoPopup: $e');
      return;
    }

    _hotVideoPopupKey.currentState?.showBottomSheet({
      'search_str': goods['product_id_str'],
    }, false);
  }

  // ===========================================
  // 骨架屏和空状态构建
  // ===========================================

  /// 构建空状态占位符
  Widget _buildEmptyState(int currentTab) {
    String emptyText = currentTab == 0 ? '暂无爆品数据' : '暂无同款数据';
    String emptyIcon = '@cdn?f878b252837e'; // 使用项目中的空状态图标

    return Container(
      height: MediaQuery.of(context).size.height * 0.6,
      margin: EdgeInsets.only(top: 60.h),
      child: Center(
        child: Column(
          children: [
            Image.network(
              resolveCDN(emptyIcon),
              width: 80.w,
              height: 80.h,
            ),
            SizedBox(height: 12.h),
            Text(
              emptyText,
              style: TextStyle(
                fontSize: 14.sp,
                color: Color(0xFF86909C),
                fontWeight: FontWeight.w400,
              ),
            ),
            SizedBox(height: 4.h),
            Text(
              '换个筛选条件试试吧',
              style: TextStyle(
                fontSize: 14.sp,
                color: Color(0xFF86909C),
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建骨架屏内容
  Widget _buildSkeletonContent(int currentTab) {
    return SkeletonLoading(
      isLoading: true,
      child: Container(
        color: Colors.white,
        height: MediaQuery.of(context).size.height,
        child: SingleChildScrollView(
          child: Column(
            children: _buildSkeletonItems(currentTab),
          ),
        ),
      ),
    );
  }

  /// 构建骨架屏项目列表
  List<Widget> _buildSkeletonItems(int currentTab) {
    switch (currentTab) {
      case 0: // 剪爆品
        return List.generate(
          10, // 增加骨架屏数量以撑满屏幕
          (index) => GoodsCardSkeleton(
            isShowPaddingTop: index == 0,
          ),
        );
      case 1: // 剪同款
        return List.generate(
          10, // 增加骨架屏数量以撑满屏幕
          (index) => VideoCardSkeleton(
            isShowPaddingTop: index == 0,
          ),
        );
      default:
        return [];
    }
  }

  // ===========================================
  // 主UI构建
  // ===========================================
  @override
  Widget build(BuildContext context) {
    super.build(context);

    return Scaffold(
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
  /// 支持不同机型的底部安全边距适配
  Widget _buildScrollToTopButton() {
    return AnimatedBuilder(
      animation: _scrollToTopAnimation,
      builder: (context, child) {
        // 安全获取底部边距，避免在某些机型上出现问题
        final MediaQueryData? mediaQuery = MediaQuery.maybeOf(context);
        final double bottomPadding = mediaQuery?.padding.bottom ?? 0.0;

        return Positioned(
          bottom:
              _ClipPagesConstants.scrollButtonBottomMargin.h + bottomPadding,
          right: _ClipPagesConstants.scrollButtonRightMargin.w,
          child: AnimatedOpacity(
            opacity: _isScrollToTopVisible ? 1.0 : 0.0,
            duration: const Duration(
              milliseconds: _ClipPagesConstants.animationDuration,
            ),
            child: AnimatedScale(
              scale: _isScrollToTopVisible ? 1.0 : 0.0,
              duration: const Duration(
                milliseconds: _ClipPagesConstants.animationDuration,
              ),
              child: GestureDetector(
                onTap: _scrollToTop,
                child: Container(
                  width: _ClipPagesConstants.scrollButtonSize.w,
                  height: _ClipPagesConstants.scrollButtonSize.w,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(
                      (_ClipPagesConstants.scrollButtonSize / 2).w,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.1),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.keyboard_arrow_up,
                    color: const Color(0xFF333333),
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
    return Column(
      children: [
        // 新的头部导航（固定不滚动）
        _buildNewHeader(),
        // 筛选器（固定不滚动）
        _buildFilterContent(),
        // 主要内容 - 使用PageView支持左右滑动
        Expanded(
          child: PageView(
            controller: _pageController,
            onPageChanged: (index) {
              setState(() {
                _currentTabs.value = index;
              });

              // 切换tab时清空列表数据和重置搜索参数
              String tabType = index == 0 ? 'goods' : 'video';
              _listsData.clearCurrent(tabType);
              _searchParams = {};
              _refreshData();
            },
            children: [
              // 剪爆品页面
              _buildTabPage(0),
              // 剪同款页面
              _buildTabPage(1),
            ],
          ),
        ),
      ],
    );
  }

  /// 构建新的头部导航
  Widget _buildNewHeader() {
    // 使用状态栏高度作为外层上内边距，避免SafeArea把内层整体"顶高"，
    // 从而导致头部与筛选条之间距离在不同机型不一致。
    final double statusBarHeight = MediaQuery.of(context).padding.top;

    return Container(
      color: Colors.white,
      padding: EdgeInsets.only(top: statusBarHeight),
      child: Container(
        height: 44.h, // 固定导航内容高度，保证不同设备下一致
        padding: EdgeInsets.symmetric(horizontal: 12.w),
        child: Row(
          children: [
            // 返回按钮
            GestureDetector(
              onTap: () => Navigator.of(context).pop(),
              child: Container(
                width: 32.w,
                height: 32.w,
                decoration: BoxDecoration(
                  color: Color(0xFFF5F5F5),
                  borderRadius: BorderRadius.circular(16.w),
                ),
                child: Icon(
                  Icons.arrow_back_ios_new,
                  size: 16.w,
                  color: Color(0xFF333333),
                ),
              ),
            ),
            // Tab栏
            Expanded(
              child: ValueListenableBuilder<int>(
                valueListenable: _currentTabs,
                builder: (context, currentTab, child) {
                  return Stack(
                    children: [
                      // Tab按钮
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _buildTabItem('剪爆品', 0, currentTab),
                          SizedBox(width: 40.w),
                          _buildTabItem('剪同款', 1, currentTab),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
            // 搜索图标
            GestureDetector(
              onTap: _navigateToSearch,
              child: Container(
                width: 32.w,
                height: 32.w,
                decoration: BoxDecoration(
                  color: Color(0xFFF5F5F5),
                  borderRadius: BorderRadius.circular(16.w),
                ),
                child: Center(
                  child: Image.network(
                    resolveCDN('@cdn?ec08952374a1'),
                    width: 16.w,
                    height: 16.w,
                    color: Color(0xFF333333),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建单个Tab项
  Widget _buildTabItem(String title, int index, int currentTab) {
    final bool isActive = currentTab == index;

    return GestureDetector(
      onTap: () => _onTabTap(index),
      child: Container(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 16.sp,
                fontWeight: isActive ? FontWeight.w500 : FontWeight.w400,
                color: isActive ? Color(0xFF1D2129) : Color(0xFF4E5969),
              ),
            ),
            SizedBox(height: 6.h),
            // 静态下划线
            Container(
              width: 20.w,
              height: 2.h,
              color: isActive ? Color(0xFF333333) : Colors.transparent,
            ),
          ],
        ),
      ),
    );
  }

  /// 处理Tab点击事件
  void _onTabTap(int index) {
    if (_currentTabs.value == index) {
      return;
    }
    setState(() {
      _currentTabs.value = index;
    });

    // 同步PageView页面
    _pageController.animateToPage(
      index,
      duration: Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );

    // 切换tab时清空列表数据和重置搜索参数
    String tabType = index == 0 ? 'goods' : 'video';
    _listsData.clearCurrent(tabType);
    _searchParams = {};
    _refreshData();
  }

  /// 导航到搜索页面
  void _navigateToSearch() {
    Navigator.pushNamed(
      context,
      RouteName.searchPage,
      arguments: {'keyword': ''},
    );
  }

  /// 构建筛选器内容
  Widget _buildFilterContent() {
    return Container(
      color: Color(0xFFFFFFFF),
      padding: EdgeInsets.fromLTRB(4.w, 10.h, 4.w, 0.h),
      child: ValueListenableBuilder<int>(
        valueListenable: _currentTabs,
        builder: (context, currentTab, child) {
          switch (currentTab) {
            case 0:
              return FilterGoods(
                onTypeChange: _handleGoodsTypeChange,
                padding: EdgeInsets.fromLTRB(12.w, 0.h, 12.w, 8.h),
              );
            case 1:
              return FilterVideo(
                onTypeChange: _handleVideoTypeChange,
                padding: EdgeInsets.fromLTRB(12.w, 0.h, 12.w, 8.h),
              );
            default:
              return SizedBox.shrink();
          }
        },
      ),
    );
  }

  /// 处理视频类型变更
  void _handleVideoTypeChange(Map<String, dynamic> params) {
    _searchParams = params;
    _refreshDataWithSkeleton();
  }

  /// 构建单个标签页内容
  /// [tabIndex] 标签页索引 (0: 剪爆品, 1: 剪同款)
  Widget _buildTabPage(int tabIndex) {
    final ScrollController controller =
        tabIndex == 0 ? _goodsScrollController : _videoScrollController;
    return RefreshIndicator(
      onRefresh: _refreshData,
      child: CustomScrollView(
        controller: controller,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          // 添加顶部间距
          SliverToBoxAdapter(
            child: SizedBox(height: 8.h),
          ),
          SliverToBoxAdapter(
            child: _buildTabContent(tabIndex),
          ),
        ],
      ),
    );
  }

  /// 构建标签页内容
  /// 包含底部安全边距适配，确保在不同机型上正确显示
  Widget _buildTabContent(int currentTab) {
    // 安全获取底部边距
    final MediaQueryData? mediaQuery = MediaQuery.maybeOf(context);
    final double bottomPadding = mediaQuery?.padding.bottom ?? 0.0;

    // 检查是否为首次加载且数据为空
    bool isFirstLoading = _paginationState.isLoading &&
        _paginationState.currentPage == 1 &&
        _isDataEmpty(currentTab);

    // 显示骨架屏的条件：首次加载或筛选器变更时的加载
    if (isFirstLoading) {
      return _buildSkeletonContent(currentTab);
    }

    // 显示空状态的条件：数据为空且不是首次加载
    if (_isDataEmpty(currentTab) && !_paginationState.isLoading) {
      return _buildEmptyState(currentTab);
    }

    return Column(
      children: [
        if (currentTab == 0)
          HomeCardGoods(
            goodsList: _listsData.goodsList,
            onOpenHotVideo: _openHotVideoPopup,
            searchParams: _searchParams,
            isShowPaddingTop: true,
          ),
        if (currentTab == 1)
          HomeCardVideo(
            videoList: _listsData.videoList,
            needPaddingTop: true,
          ),
        // 分页加载时显示简单的loading指示器
        if (_paginationState.isLoading && !isFirstLoading)
          SizedBox(
            width: double.infinity,
            height: _paginationState.currentPage == 1 ? 200.h : 100.h,
            child: PageLoading(text: '加载中...'),
          ),
        if (!_paginationState.hasMore && !_isDataEmpty(currentTab))
          Center(
            child: Padding(
              padding: EdgeInsets.all(16.0),
              child: Text(
                '没有更多数据了',
                style: TextStyle(
                  fontWeight: FontWeight.w400,
                  color: Color(0xFF666666),
                ),
              ),
            ),
          ),
        // 底部安全边距，确保内容不被底部安全区域遮挡
        SizedBox(height: bottomPadding),
        if (_isShowNoVip)
          SizedBox(
            width: double.infinity,
            height: 88,
          )
      ],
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
}

// ===========================================
// 数据模型类
// ===========================================

/// 分页状态管理类
///
/// 负责管理分页相关的状态，包括当前页码、加载状态和是否还有更多数据
class PaginationState {
  /// 当前页码，从1开始
  int currentPage = 1;

  /// 是否还有更多数据可以加载
  bool hasMore = true;

  /// 是否正在加载数据
  bool isLoading = false;

  /// 重置分页状态到初始状态
  void reset() {
    currentPage = 1;
    hasMore = true;
    isLoading = false;
  }

  /// 更新页码和是否有更多数据的状态
  /// [hasMoreData] 是否还有更多数据
  void updatePage(bool hasMoreData) {
    hasMore = hasMoreData;
    currentPage++;
  }
}

/// 列表数据管理类
///
/// 负责管理两种榜单的数据：剪爆品、剪同款
class ListsData {
  /// 剪爆品数据列表
  List<dynamic> goodsList = [];

  /// 剪同款数据列表
  List<dynamic> videoList = [];

  /// 清空所有榜单数据
  void clearAll() {
    goodsList.clear();
    videoList.clear();
  }

  /// 根据榜单类型清空对应的数据
  /// [tabType] 榜单类型：'goods'、'video'
  void clearCurrent(String tabType) {
    switch (tabType) {
      case 'goods':
        goodsList.clear();
        break;
      case 'video':
        videoList.clear();
        break;
    }
  }

  /// 根据榜单类型获取对应的数据列表
  /// [tabType] 榜单类型：'goods'、'video'
  /// 返回对应的数据列表
  List<dynamic> getCurrentList(String tabType) {
    switch (tabType) {
      case 'goods':
        return goodsList;
      case 'video':
        return videoList;
      default:
        return [];
    }
  }
}
