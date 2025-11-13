import 'package:flutter/material.dart';
import 'package:flutter_module/components/skeleton/skeleton_loading.dart';
import 'package:flutter_module/provider/user_provider.dart';
import 'package:flutter_module/utils/native_bridge.dart';
import 'package:flutter_module/utils/tool/resolve_cdn.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import '../../services/common_service.dart' as CommonService;
import '../home/components/home-card-goods.dart';
import '../home/components/home-card-video.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../../components/page_loding/page_loding.dart';
import 'package:flutter_module/pages/home/components/hot-video-popup.dart';
import './components/filter-goods.dart';

/// 搜索页面
class SearchPage extends StatefulWidget {
  final String? keyword;

  const SearchPage({Key? key, this.keyword}) : super(key: key);

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late TextEditingController _searchController;

  /// 用户状态提供者
  late UserProvider _userProvider;

  /// 热门视频弹窗的全局key
  final GlobalKey<HotVideoPopupState> _hotVideoPopupKey = GlobalKey();

  // 搜索关键词
  String _searchKeyword = '';

  // 商品相关状态
  List<dynamic> _goodsList = [];
  bool _goodsLoading = false;
  bool _goodsFinished = false;
  Map<String, dynamic> _goodsPageInfo = {
    'page': 1,
    'size': 10,
  };

  // 视频相关状态
  List<dynamic> _videoList = [];
  bool _videoLoading = false;
  bool _videoFinished = false;
  Map<String, dynamic> _videoPageInfo = {
    'page': 1,
    'size': 10,
  };

  // 滚动控制器
  late ScrollController _goodsScrollController;
  late ScrollController _videoScrollController;

  bool _goodsFirstLoadDone = false;
  bool _videoFirstLoadDone = false;

  // 筛选相关状态
  Map<String, dynamic> _filterParams = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _searchController = TextEditingController(text: widget.keyword ?? '');
    _searchKeyword = widget.keyword ?? '';

    _goodsScrollController = ScrollController();
    _videoScrollController = ScrollController();

    // 添加滚动监听
    _goodsScrollController.addListener(_onGoodsScroll);
    _videoScrollController.addListener(_onVideoScroll);

    // 添加Tab切换监听
    _tabController.addListener(_onTabChanged);

    // 页面初始化时加载商品数据
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_searchKeyword.isNotEmpty) {
        _performSearch();
      } else {
        // 即使没有关键词也加载默认数据
        _loadGoods();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _setupUserProvider();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    _goodsScrollController.dispose();
    _videoScrollController.dispose();
    super.dispose();
  }

  /// 设置用户状态提供者
  void _setupUserProvider() {
    _userProvider = Provider.of<UserProvider>(context, listen: false);
    _userProvider.addListener(_onUserStateChanged);
  }

  /// 用户状态变化处理
  void _onUserStateChanged() async {
    // 重新刷新数据
    _resetSearchState();
    await _loadGoods();
  }

  /// 商品列表滚动监听
  void _onGoodsScroll() {
    if (_goodsScrollController.position.pixels >=
        _goodsScrollController.position.maxScrollExtent - 200) {
      if (!_goodsLoading && !_goodsFinished) {
        _loadMoreGoods();
      }
    }
  }

  /// 视频列表滚动监听
  void _onVideoScroll() {
    if (_videoScrollController.position.pixels >=
        _videoScrollController.position.maxScrollExtent - 200) {
      if (!_videoLoading && !_videoFinished) {
        _loadMoreVideos();
      }
    }
  }

  /// 执行搜索
  void _performSearch() {
    if (_searchKeyword.trim().isEmpty) {
      Fluttertoast.showToast(
        msg: "请输入搜索关键词",
        toastLength: Toast.LENGTH_SHORT,
        gravity: ToastGravity.CENTER,
      );
      return;
    }

    // 重置状态
    _resetSearchState();

    // 根据当前选中的Tab加载数据
    if (_tabController.index == 0) {
      _loadGoods();
    } else {
      _loadVideos();
    }
  }

  /// 重置搜索状态
  void _resetSearchState() {
    setState(() {
      // 重置商品状态
      _goodsList.clear();
      _goodsFinished = false;
      _goodsPageInfo = {
        'page': 1,
        'size': 10,
      };
      _goodsFirstLoadDone = false;

      // 重置视频状态
      _videoList.clear();
      _videoFinished = false;
      _videoPageInfo = {
        'page': 1,
        'size': 10,
      };
      _videoFirstLoadDone = false;
    });
  }

  void _setGoodsLoading(bool loading) {
    if (mounted) {
      setState(() {
        _goodsLoading = loading;
      });
    }
  }

  void _setVideoLoading(bool loading) {
    if (mounted) {
      setState(() {
        _videoLoading = loading;
      });
    }
  }

  /// 处理筛选条件变更
  void _handleFilterChange(Map<String, dynamic> filterParams) {
    debugPrint('SearchPage: 接收到筛选条件变更，原始参数: $filterParams');

    // 转换筛选参数字段
    Map<String, dynamic> convertedParams = _convertFilterParams(filterParams);
    debugPrint('SearchPage: 转换后的筛选参数: $convertedParams');

    setState(() {
      _filterParams = convertedParams;
    });
    debugPrint('SearchPage: 开始重置搜索状态并重新加载数据');
    _resetSearchState();
    _loadGoods();
  }

  /// 转换筛选参数字段
  Map<String, dynamic> _convertFilterParams(
      Map<String, dynamic> originalParams) {
    Map<String, dynamic> converted = Map.from(originalParams);

    // 转换素材包状态字段
    if (converted.containsKey('need_material')) {
      // 素材包状态: 0全部, 2有素材
      var needMaterial = converted['need_material'];
      converted['jx_material_status'] = (needMaterial == 1) ? 2 : 0;
      converted.remove('need_material');
    }

    // 转换销量排序字段
    if (converted.containsKey('rank_type')) {
      /// 根据排序类型获取对应的销量字段
      String rankType;
      switch (converted['rank_type']) {
        case 1:
          rankType = 'day_volume';
          break;
        case 2:
          rankType = 'day7_volume';
          break;
        case 3:
          rankType = 'day30_volume';
          break;
        default:
          rankType = 'day_volume';
      }
      converted['sort_column'] = rankType;
      converted.remove('rank_type');
    }

    return converted;
  }

  /// 加载商品数据
  Future<void> _loadGoods() async {
    debugPrint('SearchPage: _loadGoods方法被调用');
    if (_goodsLoading || _goodsFinished) {
      debugPrint(
          'SearchPage: _loadGoods跳过执行 - loading: $_goodsLoading, finished: $_goodsFinished');
      return;
    }
    debugPrint('SearchPage: 开始加载商品数据');
    _setGoodsLoading(true);

    try {
      // 构建请求参数
      Map<String, dynamic> requestParams = {
        'search_str': _searchKeyword,
        'sort_column': 'day7_volume',
        'order_by': 'desc',
        'search_str_encode': 1,
        'day_type': 2,
        'jx_material_status': 2,
        ..._goodsPageInfo,
        ..._filterParams,
      };

      // 调试：打印请求参数
      print('=== 商品搜索请求参数 ===');
      print('搜索关键词: $_searchKeyword');
      print('筛选参数: $_filterParams');
      print('完整请求参数: $requestParams');
      print('========================');

      final response = await CommonService.getGoodsPage(requestParams);

      final Map<String, dynamic> responseMap = response as Map<String, dynamic>;
      final List<dynamic> newGoods = responseMap['list'] ?? [];
      final Map<String, dynamic> pageInfo = responseMap['page_info'] ?? {};
      final bool isFinished =
          (pageInfo['total_page'] ?? 1) <= (pageInfo['page'] ?? 1);

      if (mounted) {
        setState(() {
          _goodsList.addAll(newGoods);
          _goodsPageInfo['page'] = (pageInfo['page'] ?? 1) + 1;
          _goodsFinished = isFinished;
        });
      }
    } catch (e) {
      Fluttertoast.showToast(
        msg: '网络错误，请重试',
        toastLength: Toast.LENGTH_SHORT,
        gravity: ToastGravity.CENTER,
      );
    } finally {
      _setGoodsLoading(false);
      if (mounted && !_goodsFirstLoadDone) {
        setState(() {
          _goodsFirstLoadDone = true;
        });
      }
    }
  }

  /// 加载更多商品
  Future<void> _loadMoreGoods() async {
    await _loadGoods();
  }

  /// 加载视频数据
  Future<void> _loadVideos() async {
    if (_videoLoading || _videoFinished) return;
    _setVideoLoading(true);

    try {
      // 构建请求参数
      Map<String, dynamic> requestParams = {
        'search_str': _searchKeyword,
        'sort': 'product_volume',
        'order_by': 'desc',
        // 获取近30天的日期范围
        'start_date': DateTime.now()
            .subtract(const Duration(days: 30))
            .toString()
            .split(' ')[0],
        'end_date': DateTime.now().toString().split(' ')[0],
        ..._videoPageInfo,
      };

      final response = await CommonService.getQueryList(requestParams);

      final Map<String, dynamic> responseMap = response as Map<String, dynamic>;
      var data = responseMap['data'];
      final List<dynamic> newVideos = data['list'] ?? [];
      final Map<String, dynamic> pageInfo = data['page_info'] ?? {};
      final bool isFinished =
          (pageInfo['total_page'] ?? 1) <= (pageInfo['page'] ?? 1);

      if (mounted) {
        final processedVideos = newVideos
            .map((video) => {
                  'aweme_info': video,
                  'product_info': {
                    'product_id': video['product_id'],
                    'title': video['aweme_title'],
                  }
                })
            .toList();

        setState(() {
          _videoList.addAll(processedVideos);
          _videoPageInfo['page'] = (pageInfo['page'] ?? 1) + 1;
          _videoFinished = isFinished;
        });
      }
    } catch (e) {
      Fluttertoast.showToast(
        msg: '网络错误，请重试',
        toastLength: Toast.LENGTH_SHORT,
        gravity: ToastGravity.CENTER,
      );
    } finally {
      _setVideoLoading(false);
      if (mounted && !_videoFirstLoadDone) {
        setState(() {
          _videoFirstLoadDone = true;
        });
      }
    }
  }

  /// 加载更多视频
  Future<void> _loadMoreVideos() async {
    await _loadVideos();
  }

  /// Tab切换监听
  void _onTabChanged() {
    // 触发重新渲染以更新筛选器显示状态
    setState(() {});

    if (_tabController.index == 0 && _goodsList.isEmpty) {
      _loadGoods();
    } else if (_tabController.index == 1 && _videoList.isEmpty) {
      _loadVideos();
    }
  }

  void _openHotVideoPopup(dynamic goods) {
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
      'search_str': (goods['product_id_str'] != null &&
              goods['product_id_str'].toString().isNotEmpty)
          ? goods['product_id_str']
          : _searchKeyword,
    }, false);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () {
        FocusScope.of(context).unfocus();
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            icon: Icon(Icons.arrow_back_ios, color: Color(0xFF1C1C1E), size: 22),
            onPressed: () => Navigator.of(context).pop(),
          ),
          title: Text(
            '搜索',
            style: TextStyle(
              color: Color(0xFF1C1C1E),
              fontSize: 18.sp,
              fontWeight: FontWeight.w500,
            ),
          ),
          centerTitle: true,
        ),
        body: Column(
          children: [
            HotVideoPopup(key: _hotVideoPopupKey, context: context),
            _buildSearchBar(),
            _buildTabBar(),
            Expanded(
              child: _buildTabBarView(),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建搜索栏
  Widget _buildSearchBar() {
    return Container(
      color: Colors.white,
      padding: EdgeInsets.fromLTRB(12.w, 0.h, 12.w, 0.h),
      child: Container(
        height: 36.h,
        decoration: BoxDecoration(
          color: const Color(0xFFF6F6F6),
          borderRadius: BorderRadius.circular(20.r),
        ),
        child: Row(
          children: [
            Container(
              padding: EdgeInsets.only(left: 12.w),
              child: Image.network(
                resolveCDN('@cdn?9aa74a3d9c76'),
                width: 16,
                height: 16,
              ),
            ),
            Expanded(
              child: TextField(
                controller: _searchController,
                textAlignVertical: TextAlignVertical.center,
                decoration: InputDecoration(
                  hintText: '搜索商品标题ID/链接',
                  hintStyle: TextStyle(
                    color: const Color(0xFF8E8E93),
                    fontSize: 14.sp,
                  ),
                  contentPadding: EdgeInsets.symmetric(horizontal: 8.w),
                  border: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  isCollapsed: true,
                ),
                onSubmitted: (value) {
                  _searchKeyword = value.trim();
                  _performSearch();
                },
              ),
            ),
            GestureDetector(
              onTap: () {
                _searchKeyword = _searchController.text.trim();
                _performSearch();
              },
              child: Container(
                margin: EdgeInsets.only(right: 4.w),
                padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 6.h),
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(15.r),
                ),
                child: Text(
                  '搜索',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建Tab栏
  Widget _buildTabBar() {
    return Container(
      color: Colors.white,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.start,
        children: [
          // Tab栏
          Container(
            padding: EdgeInsets.only(left: 0.w),
            child: TabBar(
              controller: _tabController,
              labelColor: Color(0xFF1D2129),
              unselectedLabelColor: Color(0xFF636366),
              labelStyle: TextStyle(
                fontSize: 14.sp,
                fontWeight: FontWeight.w600,
              ),
              unselectedLabelStyle: TextStyle(
                fontSize: 14.sp,
                fontWeight: FontWeight.w500,
              ),
              indicator: _RoundedRectangleTabIndicator(
                color: const Color(0xFF1D2129),
                radius: 6,
                thickness: 3,
                width: 20,
                spacing: -4,
              ),
              indicatorSize: TabBarIndicatorSize.label,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              tabs: [
                Tab(text: '推荐商品'),
                Tab(text: '热门作品'),
              ],
            ),
          ),
          // 筛选组件
          _buildFilterSection(),
        ],
      ),
    );
  }

  /// 构建筛选区域
  Widget _buildFilterSection() {
    // 只有推荐商品tab才显示筛选
    if (_tabController.index != 0) {
      return SizedBox.shrink();
    }

    return Container(
      padding: EdgeInsets.only(left: 0.w, right: 0.w, top: 8.h, bottom: 12.h),
      child: FilterGoods(
        onTypeChange: _handleFilterChange,
        padding: EdgeInsets.fromLTRB(12.w, 0.h, 12.w, 0.h),
      ),
    );
  }

  /// 构建Tab视图
  Widget _buildTabBarView() {
    return Container(
      color: Color(0xFFF6F6F6),
      child: TabBarView(
        controller: _tabController,
        children: [
          _buildGoodsTab(),
          _buildVideosTab(),
        ],
      ),
    );
  }

  /// 构建商品Tab
  Widget _buildGoodsTab() {
    bool isFirstLoading = _goodsLoading && _goodsList.isEmpty;
    var sortColumn = 3;
    String volumeKey = 'day7_volume';
    String volumeText = '近7日销量';
    
    switch (_filterParams['sort_column']) {
      case 'day_volume':
        sortColumn = 1;
        volumeKey = 'day_volume';
        volumeText = '昨日销量';
        break;
      case 'day7_volume':
        sortColumn = 3;
        volumeKey = 'day7_volume';
        volumeText = '近7日销量';
        break;
      case 'day30_volume':
        sortColumn = 4;
        volumeKey = 'day30_volume';
        volumeText = '近30日销量';
        break;
      default:
        sortColumn = 3;
        volumeKey = 'day7_volume';
        volumeText = '近7日销量';
    }

    return SkeletonLoading(
      isLoading: isFirstLoading,
      skeleton: _buildGoodsSkeleton(),
      child: RefreshIndicator(
        onRefresh: () async {
          _resetSearchState();
          await _loadGoods();
        },
        child: _goodsList.isEmpty && !_goodsLoading && _goodsFirstLoadDone
            ? _buildEmptyState('暂无搜索结果')
            : SingleChildScrollView(
                controller: _goodsScrollController,
                child: Column(
                  children: [
                    SizedBox(height: 8.h),
                    HomeCardGoods(
                      goodsList: _goodsList,
                      isHas100: true,
                      volumeKey: volumeKey,
                      onOpenHotVideo: _openHotVideoPopup,
                      searchParams: {
                        'rank_type': sortColumn,
                        'search_str': _searchKeyword,
                        'volume_text': volumeText,
                      },
                      isShowPaddingTop: true,
                    ),
                    if (_goodsLoading) _buildLoadingContainer(),
                    if (_goodsFinished && _goodsList.isNotEmpty)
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
                  ],
                ),
              ),
      ),
    );
  }

  /// 构建视频Tab
  Widget _buildVideosTab() {
    bool isFirstLoading = _videoLoading && _videoList.isEmpty;

    return SkeletonLoading(
      isLoading: isFirstLoading,
      skeleton: _buildVideosSkeleton(),
      child: RefreshIndicator(
        onRefresh: () async {
          _resetSearchState();
          await _loadVideos();
        },
        child: _videoList.isEmpty && !_videoLoading && _videoFirstLoadDone
            ? _buildEmptyState('暂无搜索结果')
            : SingleChildScrollView(
                controller: _videoScrollController,
                child: Column(
                  children: [
                    SizedBox(height: 8.h),
                    HomeCardVideo(
                      videoList: _videoList,
                      needPaddingTop: true,
                    ),
                    if (_videoLoading) _buildLoadingContainer(),
                    if (_videoFinished && _videoList.isNotEmpty)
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
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildGoodsSkeleton() {
    return ListView.builder(
      itemCount: 10,
      itemBuilder: (context, index) {
        return HomeCardGoods.skeleton();
      },
    );
  }

  Widget _buildVideosSkeleton() {
    return ListView.builder(
      itemCount: 10,
      itemBuilder: (context, index) {
        return HomeCardVideo.skeleton();
      },
    );
  }

  /// 构建空状态
  Widget _buildEmptyState(String message) {
    return Center(
      child: Column(
        children: [
          SizedBox(
            height: 48.h,
          ),
          Image.network(
            resolveCDN('@cdn?f878b252837e'),
            width: 80.w,
            height: 80.h,
          ),
          SizedBox(height: 12.h),
          Text(
            message,
            style: TextStyle(
              color: Color(0xFF86909C),
              fontSize: 14.sp,
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 2.h),
          Text(
            '换个关键词试试',
            style: TextStyle(
              color: Color(0xFF86909C),
              fontSize: 14.sp,
            ),
            textAlign: TextAlign.center,
          )
        ],
      ),
    );
  }

  /// 构建加载容器
  Widget _buildLoadingContainer() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.only(bottom: 10.h, top: 10.h),
      child: Center(child: PageLoading(text: '加载中...')),
    );
  }
}

class _RoundedRectangleTabIndicator extends Decoration {
  final BoxPainter _painter;

  _RoundedRectangleTabIndicator(
      {required Color color,
      required double radius,
      required double thickness,
      double? width,
      double spacing = 0})
      : _painter =
            _RoundedRectanglePainter(color, radius, thickness, width, spacing);

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) {
    return _painter;
  }
}

class _RoundedRectanglePainter extends BoxPainter {
  final Paint _paint;
  final double radius;
  final double thickness;
  final double? width;
  final double spacing;

  _RoundedRectanglePainter(
      Color color, this.radius, this.thickness, this.width, this.spacing)
      : _paint = Paint()
          ..color = color
          ..isAntiAlias = true;

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    assert(configuration.size != null);
    final double indicatorWidth = width ?? configuration.size!.width;
    final double centerX =
        offset.dx + (configuration.size!.width - indicatorWidth) / 2;
    final Rect rect = Offset(centerX,
            (offset.dy + configuration.size!.height) - thickness + spacing) &
        Size(indicatorWidth, thickness);
    final RRect rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    canvas.drawRRect(rrect, _paint);
  }
}
