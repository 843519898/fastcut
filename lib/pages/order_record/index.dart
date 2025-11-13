import 'package:flutter/material.dart';
import 'package:flutter_module/components/cx-components-ui/code_dialog/index.dart';
import 'package:flutter_module/components/page_loding/page_loding.dart';
import 'package:flutter_module/utils/tool/resolve_cdn.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_module/services/vip.dart';
import 'package:intl/intl.dart';

class OrderRecordPage extends StatefulWidget {
  const OrderRecordPage({super.key});

  @override
  State<OrderRecordPage> createState() => _OrderRecordPageState();
}

class OrderRecord {
  final String orderId;
  final String orderTime;
  final String orderAmount;
  final int orderStatus;
  final int orderType;

  OrderRecord({
    required this.orderId,
    required this.orderTime,
    required this.orderAmount,
    required this.orderStatus,
    required this.orderType,
  });
}

class _OrderRecordPageState extends State<OrderRecordPage> {
  List _orderList = [];

  // 是否正在加载更多
  bool _isLoading = false;

  // 是否还有更多数据
  bool _hasMore = true;

  // 当前页码
  int _page = 1;

  // 滚动控制器
  late ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _getOrdersApi();
    _scrollController = ScrollController()..addListener(_scrollListener);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  // 滚动监听
  void _scrollListener() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 50) {
      if (!_isLoading && _hasMore) {
        _loadMore();
      }
    }
  }

  // 下拉刷新方法
  Future<void> _refreshData() async {
    await Future.delayed(const Duration(seconds: 1));
    setState(() {
      _orderList = [];
      _page = 1;
      _hasMore = true;
    });
    _getOrdersApi();
  }

  Future<void> _getOrdersApi() async {
    setState(() {
      _isLoading = true;
    });
    try {
      final res = await getOrdersList({
        'page': _page,
        'size': 10,
      });
      res as Map;
      setState(() {
        if (_page == 1) {
          _orderList = res['orders'];
        } else {
          _orderList.addAll(res['orders']);
        }
        _hasMore = _orderList.length != res['total'];
        _page++;
        _isLoading = false;
      });
    } catch (e) {
      print(e);
    }
  }

  // 加载更多方法
  Future<void> _loadMore() async {
    if (_isLoading || !_hasMore) return;
    _getOrdersApi();
  }

  orderStatusText(item) {
    switch (item['status']) {
      case 'TIMEOUT_CANCELLED':
        return Text(
          '已取消',
          style: TextStyle(
            fontSize: 12.sp,
            fontWeight: FontWeight.w400,
            color: Color(0xFFC9CDD4),
          ),
        );
      case 'COMPLETED':
        return Text(
          '已完成',
          style: TextStyle(
            fontSize: 12.sp,
            fontWeight: FontWeight.w400,
            color: Color(0xFF00B42A),
          ),
        );
      case 'PENDING_PAYMENT':
        return Text(
          '待支付',
          style: TextStyle(
            fontSize: 12.sp,
            fontWeight: FontWeight.w400,
            color: Color(0xFFF53F3F),
          ),
        );
      case 'PAYMENT_IN_PROGRESS':
        return Text(
          '支付中',
          style: TextStyle(
            fontSize: 12.sp,
            fontWeight: FontWeight.w400,
            color: Color(0xFFF53F3F),
          ),
        );
      case 'PAY_SUCCESS':
        return Text(
          '支付成功',
          style: TextStyle(
            fontSize: 12.sp,
            fontWeight: FontWeight.w400,
            color: Colors.green,
          ),
        );
      case 'REFUNDING':
        return Text(
          '退款中',
          style: TextStyle(
            fontSize: 12.sp,
            fontWeight: FontWeight.w400,
            color: Colors.red,
          ),
        );
      case 'REFUNDED':
        return Text(
          '已退款',
          style: TextStyle(
            fontSize: 12.sp,
            fontWeight: FontWeight.w400,
            color: Color(0xFF666666),
          ),
        );
      case 'FINISHED':
        return Text(
          '已结束',
          style: TextStyle(
            fontSize: 12.sp,
            fontWeight: FontWeight.w400,
            color: Color(0xFF999999),
          ),
        );
      default:
        return Container();
    }
  }

  orderRecordItem(item) {
    return Container(
      margin: EdgeInsets.only(left: 12.w, right: 12.w, top: 12.w, bottom: 0.w),
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.w),
      ),
      child: Row(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.max,
            children: [
              item['title'].contains('会员')
                  ? Row(
                    children: [
                      Image.network(
                        resolveCDN('@cdn?608b9a1197ef'),
                        width: 12.w,
                        height: 12.h,
                      ),
                      SizedBox(width: 4.w),
                      Text(item['title'], style: TextStyle(fontSize: 14.sp, color: Colors.black, fontWeight: FontWeight.w600)),
                      SizedBox(width: 8.w),
                      // Text(
                      //   '连续包月',
                      //   style: TextStyle(
                      //     fontSize: 12.sp,
                      //     fontWeight: FontWeight.w400,
                      //     color: Color(0xFF4E5969),
                      //   ),
                      // ),
                    ],
                  )
                  : Row(
                    children: [
                      Image.network(
                        resolveCDN('@cdn?3d5ce09c7b44'),
                        width: 72.w,
                        height: 22.h,
                      ),
                    ],
                  ),
              SizedBox(height: 8.h),
              Row(
                children: [
                  Text(
                    '下单时间',
                    style: TextStyle(
                      fontSize: 10.sp,
                      fontWeight: FontWeight.w400,
                      color: Color(0xFF4E5969),
                    ),
                  ),
                  SizedBox(width: 8.w),
                  Text(
                    DateFormat('yyyy-MM-dd HH:mm:ss').format(
                      DateTime.fromMillisecondsSinceEpoch(
                        int.parse(item['create_time'].toString()),
                      ),
                    ),
                    style: TextStyle(
                      fontSize: 10.sp,
                      fontWeight: FontWeight.w400,
                      color: Color(0xFF86909C),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 8.h),
              Row(
                children: [
                  Text(
                    '订单号',
                    style: TextStyle(
                      fontSize: 10.sp,
                      fontWeight: FontWeight.w400,
                      color: Color(0xFF4E5969),
                    ),
                  ),
                  SizedBox(width: 8.w),
                  Text(
                    item['order_no'],
                    style: TextStyle(
                      fontSize: 10.sp,
                      fontWeight: FontWeight.w400,
                      color: Color(0xFF86909C),
                    ),
                  ),
                ],
              ),
            ],
          ),
          Expanded(child: SizedBox()),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              orderStatusText(item),
              SizedBox(height: 18.h),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Padding(
                    padding: EdgeInsets.only(bottom: 2.h, right: 2.w),
                    child: Text(
                      '¥',
                      style: TextStyle(
                        fontSize: 12.sp,
                        fontWeight: FontWeight.w400,
                        color: Color(0xFF111111),
                      ),
                    ),
                  ),
                  Text(
                    item['price'],
                    style: TextStyle(
                      fontSize: 18.sp,
                      fontWeight: FontWeight.w400,
                      color: Color(0xFF111111),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFFF7F8FA),
      appBar: AppBar(
        scrolledUnderElevation: 0.0,
        leading: IconButton(
          onPressed: () {
            Navigator.of(context).pop();
          },
          icon: Icon(Icons.arrow_back_ios_new_rounded),
        ),
        backgroundColor: Color(0xFFffffff),
        centerTitle: true,
        title: Text(
          '订单记录',
          style: TextStyle(
            color: Color(0xFF111111),
            fontSize: 18.sp,
            fontWeight: FontWeight.w500,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              CodeDialog.show(
                context,
                title: '请联系客服',
                submitText: '协助开订单发票',
                qrCode: resolveCDN('@cdn?f21d82af5dfd'),
              );
            },
            child: Text(
              '开发票',
              style: TextStyle(color: Color(0xFF111111), fontSize: 14.sp),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refreshData,
        child: ListView.builder(
          controller: _scrollController,
          itemCount: _orderList.length + 1,
          itemBuilder: (context, index) {
            if (index < _orderList.length) {
              return orderRecordItem(_orderList[index]);
            } else {
              return _buildLoadingIndicator();
            }
          },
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
