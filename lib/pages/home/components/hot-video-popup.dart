import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../../utils/tool/resolve_cdn.dart';
import '../../../../services/common_service.dart'; // 接口
import '../../../components/page_loding/page_loding.dart';
import 'package:flutter/cupertino.dart';
// import '../../../utils/native_bridge.dart';
import 'package:fluttertoast/fluttertoast.dart'; // 添加fluttertoast导入
import 'package:flutter_module/utils/storage_util.dart';
import '../../../routes/route_name.dart' show RouteName;
import '../../../../utils/url_launcher_util.dart';
import '../../../pages/login/service/login_manager.dart';
import '../../../../provider/user_provider.dart';
import 'package:provider/provider.dart';
import 'package:flutter_module/utils/track_event.dart';

class HotVideoPopup extends StatefulWidget {
  final BuildContext context;

  HotVideoPopup({
    Key? key,
    required this.context,
  }) : super(key: key);

  @override
  State<HotVideoPopup> createState() => HotVideoPopupState();
}

class HotVideoPopupState extends State<HotVideoPopup> {
  List<Map<String, dynamic>> categoryList = [];
  List<dynamic> _videoList = [];
  StateSetter? _modalSetState;
  int _currentPage = 1;
  bool _hasMore = true;
  bool _isLoading = false;
  String search_str = '';
  List<dynamic> selectVideoList = [];
  bool showHandButton = true;
  final ScrollController _scrollController = ScrollController();
  final List<dynamic> tab = [
    {
      'name': '销量',
      'sort': 'product_volume',
    },
    {
      'name': '点赞',
      'sort': 'digg_count',
    },
    {
      'name': '评论',
      'sort': 'comment_count',
    },
  ];
  String sort = 'product_volume';
  String order_by = 'desc';

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_scrollListener);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_scrollListener);
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollListener() {
    if (_scrollController.position.pixels >=
            _scrollController.position.maxScrollExtent - 100 &&
        !_isLoading &&
        _hasMore) {
      print('_hasMore: $_hasMore');
      getHotDetailApi();
    }
  }

  void _openInAppBrowser(video, context) async {
    // 如果视频未勾选，则先勾选当前视频
    bool isSelected = selectVideoList.isNotEmpty &&
        selectVideoList[0]['aweme_id_ori'] == video['aweme_id_ori'];
    if (!isSelected) {
      _onSelectVideo(video);
    }

    final String awemeIdOri = video['aweme_id_ori'].toString();
    await UrlLauncherUtil.openDouyinVideoInApp(awemeIdOri, context);
  }

  void _onReset() {
    _currentPage = 1; // 重置页码
    _videoList = [];
    _isLoading = false;
    _hasMore = true;
    selectVideoList = [];
  }

  Future<void> showBottomSheet(goods, [bool showHandButton = true]) async {
    _onReset(); // 初始化
    TrackEvent.report('ExplosiveVideo', 'View', '', '', '{}');
    setState(() {
      search_str = goods['search_str'];
      _isLoading = false;
      this.showHandButton = showHandButton;
    });
    showModalBottomSheet(
      context: widget.context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(widget.context).size.height * 0.7,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(16.r),
        ),
      ),
      builder: (BuildContext bottomSheetContext) {
        return StatefulBuilder(
            builder: (BuildContext context, StateSetter setModalState) {
          _modalSetState = setModalState;
          // 首次加载数据
          if (_videoList.isEmpty && !_isLoading && _hasMore) {
            getHotDetailApi();
          }
          return buildListItems();
        });
      },
    );
  }

  void _onSelectVideo(video) {
    _modalSetState?.call(() {
      // 这个是多选
      // if (selectVideoList.contains(video)) {
      //   selectVideoList.remove(video);
      // } else {
      //   selectVideoList.add(video);
      // }
      // 这个是单选
      if (selectVideoList.isNotEmpty &&
          selectVideoList[0]['aweme_id_ori'] == video['aweme_id_ori']) {
        selectVideoList = [];
      } else {
        selectVideoList = [video];
      }
      print(selectVideoList);
    });
  }

  Future<void> getHotDetailApi() async {
    if (_isLoading) return;
    _modalSetState?.call(() {
      _isLoading = true;
    });
    try {
      // 获取当前日期和一个月前的日期
      final DateTime now = DateTime.now();
      final DateTime oneMonthAgo = DateTime(now.year, now.month - 1, now.day);

      // 格式化日期为 yyyy-MM-dd
      String formatDate(DateTime date) {
        return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      }

      final res = await getQueryList({
        'search_str': search_str,
        'sort': sort,
        'order_by': order_by,
        'start_date': formatDate(oneMonthAgo),
        'end_date': formatDate(now),
        'page': _currentPage,
        'size': 10,
      });
      final dynamic list = res is Map ? res['data']['list'] : null;
      print('list: $list');
      if (list != null && list.isNotEmpty) {
        _modalSetState?.call(() {
          if (_currentPage == 1) {
            _videoList = list;
          } else {
            _videoList.addAll(list);
          }
          _hasMore = list.length >= 10;
          _currentPage++;
          _isLoading = false;
        });
      } else {
        _modalSetState?.call(() {
          // 修复判空逻辑：只有第一页没有数据时才认为是真正的空数据
          if (_currentPage == 1) {
            _videoList = [];
          }
          _hasMore = false;
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error loading data: $e');
      _modalSetState?.call(() {
        _isLoading = false;
        _hasMore = false;
      });
    }
  }

  void _onClickEdit() async {
    final Map userInfo = await StorageUtil.getUserInfo();
    if (userInfo.containsKey('token') && userInfo['token'] != '') {
      Navigator.pushNamed(context, '/edit',
          arguments: {'product_id': search_str, 'clipScene': 'HotProductCut'});
      return;
    } else {
      Navigator.pushNamed(context, RouteName.normalLogin);
    }
  }

  _onClipVideo() async {
    if (selectVideoList.isEmpty) {
      Fluttertoast.showToast(
          msg: '请先选择一个视频',
          toastLength: Toast.LENGTH_SHORT,
          gravity: ToastGravity.CENTER,
          timeInSecForIosWeb: 1,
          backgroundColor: Colors.black87,
          textColor: Colors.white,
          fontSize: 16.0);
      return;
    }
    TrackEvent.report('ExplosiveVideo', 'Click', 'GenerateVideo', { 'video_id': selectVideoList[0]['aweme_id_ori'] }, '{}');
    final userProvider = context.read<UserProvider>();
    if (userProvider.isLoggedIn) {
      print(selectVideoList[0]['aweme_id_ori']);
      print(search_str);
      Navigator.pushNamed(context, RouteName.loading, arguments: {
        'aweme_id': selectVideoList[0]['aweme_id_ori'],
        'product_id': search_str
      });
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

  // 下拉刷新方法
  Future<void> _onRefresh() async {
    _currentPage = 1;
    await getHotDetailApi();
  }

  bool _isSelectedText(index) {
    return tab[index]['sort'] == sort;
  }

  bool _isSelectedIcon(index) {
    return order_by == 'desc';
  }

  Widget _buildSort(index) {
    return GestureDetector(
      onTap: () {
        _modalSetState?.call(() {
          sort = tab[index]['sort'];
          order_by = order_by == 'desc' ? 'asc' : 'desc';
          _onReset();
          _onRefresh();
        });
      },
      child: Container(
        margin: EdgeInsets.only(right: 8.w),
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
        decoration: BoxDecoration(
          color: Color(0xFFF7F8FA),
          borderRadius: BorderRadius.circular(40.r),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(tab[index]['name'],
                style: TextStyle(
                    color: sort == tab[index]['sort']
                        ? Color(0xFF000000)
                        : Color(0xFF1D2129),
                    fontSize: 12.sp,
                    fontWeight: sort == tab[index]['sort']
                        ? FontWeight.bold
                        : FontWeight.normal)),
            SizedBox(width: 2.w),
            Container(
              width: 12.w,
              height: 16.h,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    top: -3.h,
                    child: Icon(
                      sort == tab[index]['sort'] && order_by == 'asc'
                          ? Icons.arrow_drop_up
                          : Icons.arrow_drop_up_outlined,
                      size: 18.w,
                      color: sort == tab[index]['sort'] && order_by == 'asc'
                          ? Color(0xFF1D2129)
                          : Color(0xFFBBBBBB),
                    ),
                  ),
                  Positioned(
                    top: 3.h,
                    child: Icon(
                      sort == tab[index]['sort'] && order_by == 'desc'
                          ? Icons.arrow_drop_down
                          : Icons.arrow_drop_down_outlined,
                      size: 18.w,
                      color: sort == tab[index]['sort'] && order_by == 'desc'
                          ? Color(0xFF1D2129)
                          : Color(0xFFBBBBBB),
                    ),
                  ),
                ],
              ),
            )
          ],
        ),
      ),
    );
  }

  Widget _buildVideoCard(Map<String, dynamic> video) {
    bool isSelected = selectVideoList.isNotEmpty &&
        selectVideoList[0]['aweme_id_ori'] == video['aweme_id_ori'];
    String formatDuration(int? ms) {
      if (ms == null) return '00:00';
      final totalSeconds = (ms / 1000).floor();
      final minutes = (totalSeconds / 60).floor().toString().padLeft(2, '0');
      final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
      return '$minutes:$seconds';
    }

    String getNumberShow(int? number) {
      if (number == null) return '0';
      if (number < 10000) {
        return number.toString();
      }
      return '${(number / 10000).toStringAsFixed(1)}w';
    }

    return GestureDetector(
      onTap: () => _onSelectVideo(video),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8.r),
        child: Stack(
          children: [
            Image.network(
              resolveCDN(video['aweme_cover'] ?? ''),
              fit: BoxFit.cover,
              width: double.infinity,
              height: double.infinity,
              errorBuilder: (context, error, stackTrace) {
                return Container(
                  color: Colors.grey[300],
                  child: Center(
                    child: Icon(
                      Icons.error_outline,
                      color: Colors.grey[500],
                    ),
                  ),
                );
              },
            ),
            Positioned(
              top: 8.h,
              left: 8.w,
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.4),
                  borderRadius: BorderRadius.circular(20.r),
                ),
                child: Text(
                  formatDuration(video['duration']),
                  style: TextStyle(color: Colors.white, fontSize: 10.sp),
                ),
              ),
            ),
            Positioned(
              top: 6,
              right: 6,
              child: Image.network(
                  resolveCDN(
                      isSelected ? '@cdn?f61b0b46a91d' : '@cdn?915bd031e2e8'),
                  width: 16.w,
                  height: 16.h),
            ),
            Positioned.fill(
              child: Center(
                child: GestureDetector(
                  onTap: () {
                    // 只播放，不勾选
                    TrackEvent.report('ExplosiveVideo', 'Click', 'Detail', { 'video_id': video['aweme_id_ori'] }, '{}');

                    final String awemeIdOri = video['aweme_id_ori'].toString();
                    UrlLauncherUtil.openDouyinVideoInApp(awemeIdOri, context);
                  },
                  child: ClipOval(
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 5.0, sigmaY: 5.0),
                      child: Container(
                        width: 32.w,
                        height: 32.h,
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.3),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.play_arrow,
                          color: Colors.white,
                          size: 22.w,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: EdgeInsets.fromLTRB(8.w, 8.h, 8.w, 8.h),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Colors.black.withOpacity(0.6)],
                  ),
                ),
                child: Row(
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('销量',
                            style: TextStyle(
                                color: Colors.white.withOpacity(0.9),
                                fontSize: 10.sp)),
                        Text(getNumberShow(video['product_volume']),
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 10.sp,
                                fontWeight: FontWeight.w500)),
                      ],
                    ),
                    SizedBox(width: 12.w),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('点赞',
                            style: TextStyle(
                                color: Colors.white.withOpacity(0.9),
                                fontSize: 10.sp)),
                        Text(getNumberShow(video['digg_count']),
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 10.sp,
                                fontWeight: FontWeight.w500)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildListItems() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 14.h),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('选择参照的爆款视频',
                style: TextStyle(
                    color: Colors.black,
                    fontWeight: FontWeight.w500,
                    fontSize: 16.sp)),
            GestureDetector(
              onTap: () {
                Navigator.pop(widget.context);
              },
              child: Icon(Icons.close, color: Color(0xFF1C1C1E), size: 24.w),
            ),
          ],
        ),
      ),
      Padding(
        padding: EdgeInsets.symmetric(horizontal: 12.w),
        child: Row(
          children: [
            ...List.generate(
              tab.length,
              (index) => _buildSort(index),
            ),
          ],
        ),
      ),
      SizedBox(height: 12.h),
      Expanded(
        child: RefreshIndicator(
          onRefresh: _onRefresh,
          child: _isLoading && _videoList.isEmpty
              ? Center(child: PageLoading(text: '加载中...'))
              : _videoList.isEmpty
                  ? Center(
                      child: Container(
                        padding: EdgeInsets.symmetric(horizontal: 16.w),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Image.network(
                              resolveCDN('@cdn?eeb88e24ce70'),
                              width: 140.w,
                              height: 140.h,
                            ),
                            SizedBox(height: 12.h),
                            Text('未找到该商品的爆款视频',
                                style: TextStyle(
                                    color: Color(0xFF666666),
                                    fontSize: 14.sp,
                                    fontWeight: FontWeight.w500)),
                            SizedBox(height: 4.h),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text('你可以',
                                    style: TextStyle(
                                        color: Color(0xFF666666),
                                        fontSize: 14.sp,
                                        fontWeight: FontWeight.w500)),
                                GestureDetector(
                                  onTap: () => _onClickEdit(),
                                  child: Text('尝试自定义剪辑',
                                      style: TextStyle(
                                          color: Color(0xFF007AFF),
                                          fontSize: 14.sp,
                                          fontWeight: FontWeight.w500)),
                                ),
                              ],
                            )
                          ],
                        ),
                      ))
                  : NotificationListener<ScrollNotification>(
                      onNotification: (ScrollNotification scrollInfo) {
                        if (scrollInfo is ScrollEndNotification) {
                          if (scrollInfo.metrics.pixels >=
                                  scrollInfo.metrics.maxScrollExtent - 100 &&
                              !_isLoading &&
                              _hasMore) {
                            print('触发加载更多: $_currentPage');
                            getHotDetailApi();
                          }
                        }
                        return true;
                      },
                      child: GridView.builder(
                        controller: _scrollController,
                        padding: EdgeInsets.symmetric(horizontal: 12.w),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          crossAxisSpacing: 12.w,
                          mainAxisSpacing: 12.h,
                          childAspectRatio: 109 / 149,
                        ),
                        itemCount: _videoList.length + (_hasMore ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (index == _videoList.length) {
                            return Center(child: PageLoading(text: '加载中...'));
                          }
                          return _buildVideoCard(_videoList[index]);
                        },
                      )),
        ),
      ),
      // 在非首页loading状态下显示底部按钮组
      if (!(_isLoading && _currentPage == 1))
        Container(
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 16.h),
          child: _videoList.isEmpty
              ? // 无数据时只显示自定义剪辑按钮
              GestureDetector(
                  onTap: () => _onClickEdit(),
                  child: Container(
                    height: 40.h,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(48.r),
                      color: Color(0xFF1C1C1E),
                    ),
                    child: Center(
                      child: Text('自定义剪辑',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 14.sp,
                              fontWeight: FontWeight.w500)),
                    ),
                  ),
                )
              : // 有数据时显示手动创作和一键剪辑按钮
              Row(
                  children: [
                    if (showHandButton)
                    Expanded(
                      flex: 1,
                      child: GestureDetector(
                        onTap: () => _onClickEdit(),
                        child: Container(
                          height: 40.h,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(48.r),
                            border: Border.all(
                                color: selectVideoList.isNotEmpty
                                    ? Color(0xFF1C1C1E)
                                    : Color(0xFFE4E4E6)),
                          ),
                          child: Center(
                            child: Text('手动创作',
                                style: TextStyle(
                                    color: selectVideoList.isNotEmpty
                                        ? Color(0xFF1C1C1E)
                                        : Color(0xFFC7C7CC),
                                    fontSize: 14.sp,
                                    fontWeight: FontWeight.w500)),
                          ),
                        ),
                      ),
                    ),
                    if (showHandButton)
                      SizedBox(width: 12.w),
                    Expanded(
                      flex: 2,
                      child: GestureDetector(
                        onTap: () => _onClipVideo(),
                        child: Container(
                          height: 40.h,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(48.r),
                            color: selectVideoList.isNotEmpty
                                ? Color(0xFF22262C)
                                : Color(0xFFE4E4E6),
                          ),
                          child: Center(
                            child: Text('一键快剪',
                                style: TextStyle(
                                    color: selectVideoList.isNotEmpty
                                        ? Colors.white
                                        : Color(0xFFC7C7CC),
                                    fontSize: 14.sp,
                                    fontWeight: FontWeight.w500)),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      SizedBox(height: 20.h),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Container();
  }
}
