import 'package:flutter/material.dart';
import 'package:flutter_module/pages/home/components/hot-detail-card-popup.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../../utils/tool/resolve_cdn.dart';
import 'dart:convert';
import '../../../../services/common_service.dart'; // 接口
import '../../../components/page_loding/page_loding.dart';

class HotDetailPopup extends StatefulWidget {
  final BuildContext context;
  final Map searchParams;

  HotDetailPopup({
    Key? key,
    required this.context,
    required this.searchParams,
  }) : super(key: key);

  @override
  State<HotDetailPopup> createState() => HotDetailPopupState();
}

class HotDetailPopupState extends State<HotDetailPopup> {
  List<Map<String, dynamic>> categoryList = [];
  List<dynamic> _videoList = [];
  StateSetter? _modalSetState;
  int _currentPage = 1;
  bool _hasMore = true;
  bool _isLoading = false;
  bool _isInitialized = false;
  Map hot = {};
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    // 移除重复的滚动监听器，只使用NotificationListener
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> showBottomSheet(item) async {
    setState(() {
      hot = item;
      // 重置状态
      _videoList = [];
      _currentPage = 1;
      _hasMore = true;
      _isLoading = false;
      _isInitialized = false;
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
          // 首次加载数据，使用标志位避免重复请求
          if (!_isInitialized && !_isLoading) {
            _isInitialized = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              getHotDetailApi();
            });
          }
          return buildListItems();
        });
      },
    );
  }

  Future<void> getHotDetailApi() async {
    // 添加更严格的边界判断
    if (_isLoading || !_hasMore) return;

    _modalSetState?.call(() {
      _isLoading = true;
    });
    Map params = {};
    if (widget.searchParams['type'] == '3' ||
        widget.searchParams.containsKey('type') == false) {
      params = {
        'category_id': int.parse(widget.searchParams['category_id'] ?? '-1'),
        'create_time_filter': -1,
        'date_type': int.parse(widget.searchParams['date_type'] ?? '1'),
        'promote_type': 1,
        'search_type': 12,
        'sort': 'digg_count',
        'title': hot['title'],
        'page': _currentPage,
        'size': 10,
      };
    }
    if (widget.searchParams['type'] == '4') {
      params = {
        'category_id': int.parse(widget.searchParams['category_id'] ?? '-1'),
        'create_time_filter': -1,
        'date_type': int.parse(widget.searchParams['date_type'] ?? '1'),
        'promote_type': 1,
        'search_type': 3,
        'sort': 'digg_count',
        'title': hot['title'],
        'page': _currentPage,
        'size': 10,
        'index': hot['rank'],
      };
    }
    if (widget.searchParams['type'] == '2') {
      params = {
        'create_time_filter': -1,
        'date_type': int.parse(widget.searchParams['date_type'] ?? '0'),
        'hot_inner_type':
            int.parse(widget.searchParams['hot_inner_type'] ?? '1'),
        'hot_type': 1,
        'search_type': 1,
        'sort': 'digg_count',
        'title': hot['title'],
        'page': _currentPage,
        'size': 10,
        'index': hot['rank'],
      };
    }
    if (widget.searchParams['type'] == '1') {
      params = {
        'create_time_filter': -1,
        'hot_inner_type':
            int.parse(widget.searchParams['hot_inner_type'] ?? '1'),
        'hot_type': 2,
        'search_type': 1,
        'sort': 'digg_count',
        'title': hot['title'],
        'page': _currentPage,
        'size': 10,
        'index': hot['rank'],
      };
    }

    try {
      final res = await getHotApiDetail(params);
      final dynamic list = res is Map ? res['data']['data']['list'] : null;

      _modalSetState?.call(() {
        _isLoading = false;

        if (list != null && list.length > 0) {
          if (_currentPage == 1) {
            _videoList = List.from(list); // 创建新列表避免引用问题
          } else {
            _videoList.addAll(list);
          }
          _hasMore = list.length >= 10;
          _currentPage++;
        } else {
          _hasMore = false;
        }
      });
    } catch (e) {
      print('Error loading data: $e');
      _modalSetState?.call(() {
        _isLoading = false;
        // 发生错误时不改变_hasMore状态，允许用户重试
      });
    }
  }

  // 下拉刷新方法
  Future<void> _onRefresh() async {
    _modalSetState?.call(() {
      _currentPage = 1;
      _hasMore = true;
      _isLoading = false;
      _videoList.clear();
    });
    await getHotDetailApi();
  }

  /// 构建空状态占位符
  Widget _buildEmptyState() {
    return Container(
      height: 300.h,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80.w,
              height: 80.h,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8.r),
              ),
              child: Image.network(resolveCDN('@cdn?3741ff90e9b8')),
            ),
            SizedBox(height: 12.h),
            Text(
              '暂无相关数据',
              style: TextStyle(
                fontSize: 14.sp,
                color: Color(0xFF86909C),
                fontWeight: FontWeight.w400,
              ),
            )
          ],
        ),
      ),
    );
  }

  Widget buildListItems() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        height: 50.h,
        child: Center(
          child: Text('相关视频',
              style: TextStyle(
                  color: Colors.black,
                  fontWeight: FontWeight.w600,
                  fontSize: 16.sp)),
        ),
      ),
      Container(
        width: double.infinity,
        height: 33.h,
        margin: EdgeInsets.only(left: 12.w, right: 12.w),
        decoration: BoxDecoration(
            color: Color(0xFFF5F7F9), borderRadius: BorderRadius.circular(8)),
        child: Row(
          children: [
            SizedBox(width: 12.w),
            Text('选题热点',
                style: TextStyle(color: Color(0xFF666666), fontSize: 12.sp)),
            SizedBox(width: 8.w),
            Text(hot['title'],
                style: TextStyle(
                    color: Colors.black,
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w600)),
          ],
        ),
      ),
      SizedBox(height: 12.h),
      Expanded(
        child: RefreshIndicator(
          onRefresh: _onRefresh,
          child: _isLoading && _videoList.isEmpty
              ? Center(child: PageLoading(text: '加载中...'))
              : _videoList.isEmpty && !_isLoading
                  ? _buildEmptyState()
                  : NotificationListener<ScrollNotification>(
                      onNotification: (ScrollNotification scrollInfo) {
                        // 优化滚动触发逻辑
                        if (scrollInfo is ScrollUpdateNotification &&
                            scrollInfo.metrics.axis == Axis.vertical) {
                          // 减少触发距离，提前加载
                          if (scrollInfo.metrics.pixels >=
                                  scrollInfo.metrics.maxScrollExtent - 100 &&
                              !_isLoading &&
                              _hasMore &&
                              _videoList.isNotEmpty) {
                            getHotDetailApi();
                          }
                        }
                        return true;
                      },
                      child: ListView.builder(
                        controller: _scrollController,
                        itemCount: _videoList.length + 1, // 总是显示底部项
                        itemBuilder: (context, index) {
                          if (index == _videoList.length) {
                            // 底部加载提示
                            if (_isLoading) {
                              return ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight: 60.h,
                                  maxHeight: 80.h,
                                ),
                                child: Container(
                                  padding: EdgeInsets.symmetric(vertical: 8.h),
                                  alignment: Alignment.center,
                                  child: PageLoading(text: '加载中...'),
                                ),
                              );
                            } else if (!_hasMore && _videoList.isNotEmpty) {
                              return Container(
                                height: 50.h,
                                alignment: Alignment.center,
                                child: Text('没有更多数据了',
                                    style: TextStyle(
                                        color: Color(0xFF999999),
                                        fontSize: 14.sp)),
                              );
                            } else {
                              return SizedBox(height: 20.h);
                            }
                          } else if (index == 0) {
                            // 使用HotDetailCardPopup渲染视频列表
                            return HotDetailCardPopup(videoList: _videoList);
                          } else {
                            return SizedBox(); // 这里不会被执行到，因为HotDetailCardPopup已经处理了所有视频
                          }
                        },
                      ),
                    ),
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Container();
  }
}
