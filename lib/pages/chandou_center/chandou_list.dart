import 'package:flutter/material.dart';
import 'package:flutter_module/components/page_loding/page_loding.dart';
import 'package:flutter_module/utils/tool/resolve_cdn.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'components/my_chandou.dart';
import '../../services/vip.dart';
import 'package:intl/intl.dart';
import 'package:flutter/services.dart';

class ChandouListPage extends StatefulWidget {
  final dynamic params;

  const ChandouListPage({super.key, required this.params});

  @override
  State<ChandouListPage> createState() => _ChandouListPageState();
}

class ChandouRecord {
  final String title;
  final String time;
  final String amount;
  final String status;
  final String type;

  ChandouRecord({
    required this.title,
    required this.time,
    required this.amount,
    required this.status,
    required this.type,
  });
}

class _ChandouListPageState extends State<ChandouListPage> {
  // 模拟的数据列表
  List<String> _items = List.generate(20, (index) => "Item $index");

  // 是否正在加载更多
  bool _isLoading = false;

  // 是否还有更多数据
  bool _hasMore = true;

  // 当前页码
  int _currentPage = 1;

  // 滚动控制器
  late ScrollController _scrollController;

  Map chandouInfo = {
    'total': 0,
    'vip': 0,
    'single': 0,
    'gift': 0
  };
  
  List chandouDetailList = [];

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController()..addListener(_scrollListener);
    _getChanDou();
    _loadMore();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  // 滚动监听
  void _scrollListener() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 300) {
      if (!_isLoading && _hasMore) {
        _loadMore();
      }
    }
  }

  void _getChanDou() async{
    final res = await getUserChanDou();
    setState(() {
      chandouInfo = res as Map;
      // chandouDetailList = chandouInfo['usage_logs'];
    });
  }

  // 下拉刷新方法
  Future<void> _refreshData() async {
    await Future.delayed(const Duration(seconds: 1));
    setState(() {
      _items = List.generate(20, (index) => "刷新后的 Item $index");
      _currentPage = 1;
      _hasMore = true;
    });
  }

  // 加载更多方法
  Future<void> _loadMore() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final res = await getBeanLogs({
        'page': _currentPage,
        'size': 10,
      });
      res as Map;
      setState(() {
        if (_currentPage == 1) {
          chandouDetailList = res['records'];
        } else {
          chandouDetailList.addAll(res['records']);
        }
        _hasMore = res['records'].length >= 10;
        _currentPage++;
        _isLoading = false;
      });
    } catch (e) {
      print(e);
    } finally {
      setState(() {
        _isLoading = false;
      });
    }



    // await Future.delayed(const Duration(seconds: 1));

    // 模拟只加载3页数据
    // if (_page < 3) {
    //   final newItems = List.generate(
    //     10,
    //     (index) => "第 ${_page + 1} 页 Item ${index + _items.length}",
    //   );
    //
    //   setState(() {
    //     _items.addAll(newItems);
    //     _page++;
    //     _isLoading = false;
    //   });
    // } else {
    //   setState(() {
    //     _hasMore = false;
    //     _isLoading = false;
    //   });
    // }
  }

  String formatDateTime(String timestamp) {
    // 将时间戳转换为DateTime对象
    DateTime dateTime = DateTime.fromMillisecondsSinceEpoch(int.parse(timestamp));
    // 格式化为指定格式
    return DateFormat('yyyy-MM-dd HH:mm:ss').format(dateTime);
  }

  chandouRecordItem({required ChandouRecord chandouRecord}) {
    return Container(
      margin: EdgeInsets.only(left: 12.w, right: 12.w, top: 12.w, bottom: 0.w),
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Color(0xFFF7F8FA),
        borderRadius: BorderRadius.circular(12.w),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            mainAxisAlignment: MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                chandouRecord.title,
                style: TextStyle(
                  fontSize: 14.sp,
                  color: Color(0xFF111111),
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(height: 8.h),
              Text(
                chandouRecord.time,
                style: TextStyle(
                  fontSize: 12.sp,
                  color: Color(0xFF4E5969),
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
          Expanded(child: Column(children: [])),
          Text(
            '-',
            style: TextStyle(
              fontSize: 14.sp,
              color: Color(0xFF111111),
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            chandouRecord.amount,
            style: TextStyle(
              fontSize: 14.sp,
              color: Color(0xFF111111),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFFffffff),
      appBar: AppBar(
        scrolledUnderElevation: 0.0,
        leading: IconButton(
          onPressed: () {
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            } else {
              SystemNavigator.pop();
            }
          },
          icon: Icon(Icons.arrow_back_ios_new_rounded),
        ),
        backgroundColor: Color(0xFFffffff),
        centerTitle: true,
        title: Text(
          '蝉豆明细',
          style: TextStyle(
            color: Color(0xFF111111),
            fontSize: 18.sp,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _refreshData,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 12.h),
              child: MyChandou(chandouInfo: chandouInfo),
            ),
            Padding(
              padding: EdgeInsets.only(
                left: 12.w,
                right: 12.w,
                top: 2.h,
                bottom: 12.h,
              ),
              child: Text(
                '使用明细',
                style: TextStyle(
                  fontSize: 14.sp,
                  color: Color(0xFF111111),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Expanded(
              child: ListView.builder(
                controller: _scrollController,
                itemCount: chandouDetailList.length + 1,
                itemBuilder: (context, index) {
                  if (index < chandouDetailList.length) {
                    return chandouRecordItem(
                      chandouRecord: ChandouRecord(
                        title: chandouDetailList[index]['scene'],
                        time: formatDateTime(chandouDetailList[index]['created_at']),
                        amount: chandouDetailList[index]['usage'].toString(),
                        status: '成功',
                        type: '充值',
                      ),
                    );
                  } else {
                    return _buildLoadingIndicator();
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 加载指示器组件
  Widget _buildLoadingIndicator() {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Center(
        child:
            _hasMore
                ? const PageLoading(text: '加载中...')
                : const Padding(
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
    );
  }
}
