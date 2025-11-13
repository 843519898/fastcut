import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_module/utils/native_bridge.dart';
import 'package:flutter_module/utils/storage_util.dart';
import 'package:flutter_module/utils/tool/file_picker_util.dart';
import 'package:flutter_module/utils/tool/resolve_cdn.dart';
import 'package:flutter_module/utils/tool/token_manager.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fluttertoast/fluttertoast.dart';
import './filter-goods.dart';
import './filter-video.dart';
import './filter-hot.dart';
import '../../../config/app_env.dart';
import 'package:flutter_module/utils/track_event.dart';
import '../../../../routes/route_name.dart';

/// 标签页搜索组件 - 主要包含商品榜、视频榜、热点榜的切换和筛选功能
class TabsSearch extends StatefulWidget {
  /// 商品类型变更回调
  final Function(Map<String, dynamic>) onGoodsTypeChange;

  /// 视频类型变更回调
  final Function(Map<String, dynamic>)? onVideoTypeChange;

  /// 热点类型变更回调
  final Function(Map<String, dynamic>)? onHotTypeChange;

  /// 当前激活的标签页索引
  final ValueNotifier<int> currentTabs;

  /// 滚动到顶部的回调
  final VoidCallback? onScrollToTop;

  const TabsSearch({
    super.key,
    required this.onGoodsTypeChange,
    this.onVideoTypeChange,
    this.onHotTypeChange,
    required this.currentTabs,
    this.onScrollToTop,
  });

  @override
  State<TabsSearch> createState() => _TabsSearchState();
}

class _TabsSearchState extends State<TabsSearch> {
  /// 标签页列表配置
  static const List<Map<String, dynamic>> _tabsList = [
    {'title': '商品榜', 'value': 0},
    {'title': '视频榜', 'value': 1},
    {'title': '热点榜', 'value': 2},
  ];

  /// 获取当前标签页的参数
  Map<String, dynamic> _getCurrentTabParams() {
    return {
      // 可以在这里添加通用的标签页参数
    };
  }

  /// 处理标签页参数变更
  void _handleTabParamsChange(Map<String, dynamic> params) {
    final currentTab = widget.currentTabs.value;
    final combinedParams = {...params, ..._getCurrentTabParams()};

    switch (currentTab) {
      case 0: // 商品榜
        widget.onGoodsTypeChange(combinedParams);
        break;
      case 1: // 视频榜
        widget.onVideoTypeChange?.call(combinedParams);
        break;
      case 2: // 热点榜
        widget.onHotTypeChange?.call(combinedParams);
        break;
    }
  }

  /// 构建单个标签页按钮
  Widget _buildTabButton(int index) {
    return ValueListenableBuilder<int>(
      valueListenable: widget.currentTabs,
      builder: (context, currentTab, child) {
        final bool isActive = currentTab == index;
        final Map<String, dynamic> tabData = _tabsList[index];

        return GestureDetector(
          onTap: () => _onTabTap(index),
          child: Container(
            padding: EdgeInsets.fromLTRB(12.w, 14.h, 12.w, 8.h),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // 激活状态的下划线装饰
                if (isActive)
                  Positioned(
                    bottom: 0,
                    child: Image.network(
                      resolveCDN('@cdn?7ad06d14a87a'),
                      width: 48.w,
                    ),
                  ),
                // 标签文本
                Text(
                  tabData['title'],
                  style: TextStyle(
                    color: isActive ? Color(0xFF333333) : Color(0xFF999999),
                    fontSize: isActive ? 15.sp : 14.sp,
                    fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 构建标签页头部
  Widget _buildTabHeader() {
    return Row(
      children: List.generate(
        _tabsList.length,
        (index) => _buildTabButton(index),
      ),
    );
  }

  /// 构建筛选器内容
  Widget _buildFilterContent() {
    return ValueListenableBuilder<int>(
      valueListenable: widget.currentTabs,
      builder: (context, currentTab, child) {
        switch (currentTab) {
          case 0:
            return FilterGoods(onTypeChange: _handleTabParamsChange);
          case 1:
            return FilterVideo(onTypeChange: _handleTabParamsChange);
          case 2:
            return FilterHot(onTypeChange: _handleTabParamsChange);
          default:
            return SizedBox.shrink();
        }
      },
    );
  }

  /// 处理标签页点击事件
  void _onTabTap(int index) {
    if (widget.currentTabs.value == index) {
      return; // 如果已经是当前标签，不执行任何操作
    }

    // 更新当前标签页
    widget.currentTabs.value = index;
    widget.onGoodsTypeChange(_getCurrentTabParams());

    // 发送埋点事件
    _trackTabClickEvent(index);
  }

  /// 发送标签页点击埋点事件
  void _trackTabClickEvent(int index) {
    final Map<int, String> eventMap = {
      0: 'ExplosiveGoodsList',
      1: 'ExplosiveVideoList',
      2: 'HotList',
    };

    TrackEvent.report('Home', 'Click', eventMap[index] ?? '', '', '{}');
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
        ),
      ),
      child: Column(
        children: [
          // 标签页头部
          _buildTabHeader(),
          // 筛选器内容
          _buildFilterContent(),
        ],
      ),
    );
  }
}

/// 可悬浮的标签页搜索头部代理
/// 用于在滚动时固定在顶部，并显示功能按钮
class StickyTabsSearchDelegate extends SliverPersistentHeaderDelegate {
  /// 子组件
  final TabsSearch child;

  /// 滚动到顶部的回调
  final VoidCallback? onScrollToTop;

  /// 是否强制显示吸顶效果
  final bool forceSticky;

  /// 内容高度
  double contentHeight = 90.h;

  StickyTabsSearchDelegate({
    required this.child,
    this.onScrollToTop,
    this.forceSticky = false,
  });

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    // 计算动画进度和状态
    final AnimationState animationState = _calculateAnimationState(
      shrinkOffset,
      context,
    );

    return Container(
      height: contentHeight,
      decoration: _buildBackgroundDecoration(),
      child: Column(
        children: [
          // 吸顶时显示的功能按钮区域
          _buildStickyFunctionArea(animationState, context),
          // 主要内容区域
          Expanded(child: child),
        ],
      ),
    );
  }

  /// 计算动画状态
  AnimationState _calculateAnimationState(
    double shrinkOffset,
    BuildContext context,
  ) {
    // 当开始滚动时，直接显示吸顶效果，不使用渐进式动画
    final bool isSticky = forceSticky || shrinkOffset > 0;
    final double progress = forceSticky ? 1.0 : (isSticky ? 1.0 : 0.0);

    // 计算各种高度参数 - 安全地获取MediaQuery
    final MediaQueryData? mediaQuery = MediaQuery.maybeOf(context);
    final double topPadding = mediaQuery?.padding.top ?? 0.0;
    final double buttonHeight = 46.h;
    final double verticalPadding = 14.h;
    final double stickyContentHeight = buttonHeight + verticalPadding;
    final double totalStickyHeight = topPadding + stickyContentHeight;

    // 动态计算总高度
    contentHeight = isSticky ? (90.h + totalStickyHeight) : 90.h;

    return AnimationState(
      progress: progress,
      isSticky: isSticky,
      topPadding: topPadding,
      totalStickyHeight: totalStickyHeight,
    );
  }

  /// 构建背景装饰
  BoxDecoration _buildBackgroundDecoration() {
    return BoxDecoration(
      image: DecorationImage(
        image: NetworkImage(resolveCDN('@cdn?ce0debbdd8a3')),
        fit: BoxFit.cover,
      ),
      borderRadius: BorderRadius.only(
        topLeft: Radius.circular(20),
        topRight: Radius.circular(20),
      ),
    );
  }

  /// 构建吸顶功能按钮区域
  Widget _buildStickyFunctionArea(AnimationState state, BuildContext context) {
    return Container(
      height: state.isSticky ? state.totalStickyHeight : 0,
      clipBehavior: Clip.hardEdge,
      decoration: BoxDecoration(),
      child: state.isSticky
          ? Opacity(
              opacity: state.progress,
              child: _buildFunctionButtonRow(state, context),
            )
          : SizedBox.shrink(),
    );
  }

  /// 构建功能按钮行
  Widget _buildFunctionButtonRow(AnimationState state, BuildContext context) {
    return Container(
      height: state.totalStickyHeight,
      padding: EdgeInsets.only(top: state.topPadding + 4.h, bottom: 10.h),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: BouncingScrollPhysics(),
        child: Row(
          children: [
            SizedBox(width: 12.w),
            ..._buildFunctionButtons(state, context),
            SizedBox(width: 12.w),
          ],
        ),
      ),
    );
  }

  /// 构建功能按钮列表
  List<Widget> _buildFunctionButtons(
    AnimationState state,
    BuildContext context,
  ) {
    final List<FunctionButtonConfig> buttons = [
      FunctionButtonConfig(
        icon: resolveCDN('@cdn?4ddb958fee58'),
        onTap: () => _navigateToSearch(context),
        isIcon: true,
      ),
      FunctionButtonConfig(
          title: '一键快剪', onTap: () => _handleOneClickEdit(context)),
      FunctionButtonConfig(
        title: 'AI数字人',
        onTap: () => _handleAIDigitalPerson(context),
      ),
      FunctionButtonConfig(
        title: '自由剪辑',
        onTap: () => _handleFreeEdit(context),
      ),
      FunctionButtonConfig(
        title: '视频去重',
        onTap: () => _handleVideoDeduplication(context),
      ),
      FunctionButtonConfig(
        icon: resolveCDN('@cdn?782ea31112a5'),
        onTap: () => _handleScrollToTop(),
        isIcon: true,
      ),
    ];

    return buttons
        .map((config) {
          return _buildAnimatedFunctionItem(config, state);
        })
        .expand((widget) => [widget, SizedBox(width: 8.w)])
        .toList()
      ..removeLast(); // 移除最后一个间距
  }

  /// 构建带动画的功能按钮项
  Widget _buildAnimatedFunctionItem(
    FunctionButtonConfig config,
    AnimationState state,
  ) {
    return Transform.scale(
      scale: 0.8 + (0.2 * state.progress),
      child: GestureDetector(
        onTap: () {
          // 如果是箭头图标，添加点击动画效果
          if (config.isIcon && config.icon?.contains('782ea31112a5') == true) {
            _handleScrollToTopWithAnimation();
          } else {
            config.onTap();
          }
        },
        child: config.isIcon
            ? _buildIconWithAnimation(config, state)
            : _buildFunctionButton(config.title!),
      ),
    );
  }

  /// 构建带动画的图标（支持搜索图标和箭头图标）
  Widget _buildIconWithAnimation(
    FunctionButtonConfig config,
    AnimationState state,
  ) {
    // 判断是否为箭头图标
    final bool isArrowIcon = config.icon?.contains('782ea31112a5') == true;

    return AnimatedScale(
      scale: 1.0,
      duration: Duration(milliseconds: 150),
      child: Container(
        width: 32.w,
        height: 32.h,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16.w),
          color: Colors.white.withValues(alpha: 0.9),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.1),
              blurRadius: 4,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16.w),
          child: Image.network(
            config.icon!,
            width: isArrowIcon ? 20.w : 18.w,
            height: isArrowIcon ? 20.w : 18.w,
            fit: BoxFit.contain,
            errorBuilder: (context, error, stackTrace) {
              // 如果图片加载失败，显示默认图标
              return Icon(
                isArrowIcon ? Icons.keyboard_arrow_up : Icons.search,
                color: Color(0xFF333333),
                size: isArrowIcon ? 20.w : 18.w,
              );
            },
            loadingBuilder: (context, child, loadingProgress) {
              if (loadingProgress == null) return child;
              return Center(
                child: SizedBox(
                  width: 16.w,
                  height: 16.w,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      Color(0xFF333333),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  /// 处理滚动到顶部并添加动画效果
  void _handleScrollToTopWithAnimation() {
    // 触发视觉反馈
    HapticFeedback.lightImpact();

    // 触发动画效果并调用回调
    _handleScrollToTop();
  }

  /// 构建功能按钮样式
  Widget _buildFunctionButton(String title) {
    return Container(
      width: 80.w,
      height: 46.h,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12.r),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFECF7FF),
            Color(0xCCFFFFFF),
            Color(0xCCFFFFFF),
            Color(0xFFF0EEFF),
          ],
          stops: [0.0, 0.37, 0.76, 1.0],
        ),
        border: Border.all(color: Colors.white, width: 1.w),
      ),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 14.sp,
          fontWeight: FontWeight.bold,
          color: Color(0xFF111111),
        ),
      ),
    );
  }

  // ===========================================
  // 功能按钮事件处理方法
  // ===========================================

  /// 导航到搜索页面
  void _navigateToSearch(context) async {
    try {
      final Map userInfo = await StorageUtil.getUserInfo();
      final String token = userInfo['token'] ?? '';
      final bool isLoggedIn = token.isNotEmpty;

      if (isLoggedIn) {
        // 需要通过回调或其他方式获取context，这里暂时注释
        Navigator.pushNamed(
          context,
          RouteName.searchPage,
          arguments: {'keyword': ''},
        );
      } else {
        Navigator.pushNamed(context, RouteName.normalLogin);
      }
    } catch (e) {
      debugPrint('Error navigating to search: $e');
      NativeBridge.openUserLogin();
    }
  }

  /// 处理一键快剪功能
  void _handleOneClickEdit(context) async {
    TrackEvent.report('Home', 'Click', 'NowSelect', '', '{}');

    // 跳转到剪辑页面
    Navigator.pushNamed(context, RouteName.clipPages);
  }

  /// 处理AI数字人功能
  void _handleAIDigitalPerson(context) async {
    try {
      final Map userInfo = await StorageUtil.getUserInfo();
      final String token = userInfo['token'] ?? '';
      final bool isLoggedIn = token.isNotEmpty;

      if (isLoggedIn) {
        TrackEvent.report('Home', 'Click', 'CutDigitalHuman', '', '{}');
        Navigator.pushNamed(
          context,
          RouteName.h5RoutePage,
          arguments: {
            'url': '${AppEnv.h5BaseUrl}/h5/kj/digital-people?is_navi=0',
          },
        );
      } else {
        NativeBridge.openUserLogin();
      }
    } catch (e) {
      debugPrint('Error in AI digital person: $e');
      NativeBridge.openUserLogin();
    }
  }

  /// 处理自由剪辑功能
  void _handleFreeEdit(context) async {
    final token = await TokenManager.getToken();

    if (token == null || token.isEmpty) {
      // 未登录，跳转到登录页面
      Navigator.pushNamed(context, RouteName.normalLogin);
    } else {
      // 已登录，跳转到自由剪辑页面
      TrackEvent.report('Home', 'Click', 'CutVideo', '', '{}');
      Navigator.pushNamed(context, '/edit');
    }
  }

  /// 处理视频去重功能
  void _handleVideoDeduplication(context) async {
    final token = await TokenManager.getToken();

    if (token == null || token.isEmpty) {
      // 未登录，跳转到登录页面
      Navigator.pushNamed(context, RouteName.normalLogin);
    } else {
      try {
        // 调用视频选择方法
        List<String> selectedVideos = await FilePickerUtil.pickVideos(
          maxVideos: 1, // 限制只能选择1个视频
          maxDuration: const Duration(minutes: 10), // 限制视频最大时长为10分钟
        );

        if (selectedVideos.isNotEmpty) {
          String videoPath = selectedVideos[0];
          print('选择的视频路径: $videoPath');

          // 将视频复制到临时目录并重命名为时间戳
          String timestamp = DateTime.now().millisecondsSinceEpoch.toString();
          String tempPath = await FilePickerUtil.copyToTempDirectory(videoPath);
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
    }
  }

  /// 处理滚动到顶部
  void _handleScrollToTop() {
    onScrollToTop?.call();
  }

  @override
  double get maxExtent => contentHeight;

  @override
  double get minExtent => contentHeight;

  @override
  bool shouldRebuild(covariant SliverPersistentHeaderDelegate oldDelegate) {
    return true;
  }
}

/// 动画状态数据类
class AnimationState {
  /// 动画进度 (0.0 - 1.0)
  final double progress;

  /// 是否处于吸顶状态
  final bool isSticky;

  /// 顶部安全区域高度
  final double topPadding;

  /// 吸顶区域总高度
  final double totalStickyHeight;

  const AnimationState({
    required this.progress,
    required this.isSticky,
    required this.topPadding,
    required this.totalStickyHeight,
  });
}

/// 功能按钮配置类
class FunctionButtonConfig {
  /// 按钮标题
  final String? title;

  /// 按钮图标URL
  final String? icon;

  /// 点击回调
  final VoidCallback onTap;

  /// 是否为图标类型
  final bool isIcon;

  const FunctionButtonConfig({
    this.title,
    this.icon,
    required this.onTap,
    this.isIcon = false,
  });
}
