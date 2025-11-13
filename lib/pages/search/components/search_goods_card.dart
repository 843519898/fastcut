import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../utils/tool/cx_tools.dart';
import '../../../utils/storage_util.dart';
import '../../../utils/native_bridge.dart';
import '../../../routes/route_name.dart';
import '../../../config/app_env.dart';

/// 搜索页面商品卡片组件
class SearchGoodsCard extends StatelessWidget {
  final List<dynamic> goodsList;
  final Function(Map<String, dynamic>)? onOpenHotVideo;

  const SearchGoodsCard({
    Key? key,
    required this.goodsList,
    this.onOpenHotVideo,
  }) : super(key: key);

  /// 处理一键快剪按钮点击
  void _onButtonClip(goods) {
    onOpenHotVideo?.call(goods);
  }

  /// 跳转到商品详情页
  void _onGoDetail(goods, context) async {
    final Map userInfo = await StorageUtil.getUserInfo();
    final token = userInfo['token'] ?? '';
    bool isLoggedIn = token != '';
    if (isLoggedIn) {
      String product_id = goods['product_id'];
      Navigator.pushNamed(
        context,
        RouteName.h5RoutePage,
        arguments: {'url': AppEnv.buildGoodsDetailUrl(product_id)},
      );
    } else {
      NativeBridge.openUserLogin();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (goodsList.isEmpty) {
      return SizedBox.shrink();
    }

    return Container(
      color: Colors.white,
      child: Column(
        children: goodsList.asMap().entries.map((entry) {
          var goods = entry.value;
          return GestureDetector(
            onTap: () => _onGoDetail(goods, context),
            child: Container(
              padding: EdgeInsets.all(12.w),
              decoration: BoxDecoration(
                color: Colors.white,
              ),
              child: Row(
                children: [
                  // 商品图片
                  ClipRRect(
                    borderRadius: BorderRadius.all(Radius.circular(8)),
                    child: Image.network(
                      solveCdnImgUrlResize(
                            80,
                            goods['cover'] ?? goods['product_url'] ?? '',
                          ) ??
                          '',
                      width: 80.w,
                      height: 80.h,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          width: 80.w,
                          height: 80.h,
                          color: Colors.grey[200],
                          child: Icon(Icons.error_outline),
                        );
                      },
                    ),
                  ),
                  // 商品信息
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(left: 8.w),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // 商品标题
                          Text(
                            goods['title'] ?? '',
                            style: TextStyle(
                              fontSize: 14.sp,
                              color: Color(0xFF111111),
                              fontWeight: FontWeight.w400,
                              decoration: TextDecoration.none,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          SizedBox(height: 8.h),
                          // 价格和销量信息
                          Row(
                            children: [
                              Text(
                                '¥',
                                style: TextStyle(
                                  fontSize: 12.sp,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xff333333),
                                  decoration: TextDecoration.none,
                                ),
                              ),
                              Text(
                                '${getJxPriceFromMap(goods)}',
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xff333333),
                                  decoration: TextDecoration.none,
                                ),
                              ),
                              SizedBox(width: 8.w),
                              Text(
                                '7日销量',
                                style: TextStyle(
                                  fontSize: 12.sp,
                                  fontWeight: FontWeight.w400,
                                  color: Color(0xff999999),
                                  decoration: TextDecoration.none,
                                ),
                              ),
                              SizedBox(width: 4.w),
                              Text(
                                getNumberFloorShow(goods['volume']),
                                style: TextStyle(
                                  fontWeight: FontWeight.w400,
                                  fontSize: 12.sp,
                                  color: Color(0xff666666),
                                  decoration: TextDecoration.none,
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 8.h),
                          // 佣金标签和操作按钮
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  // 佣金标签
                                  Container(
                                    height: 20.h,
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 4.w,
                                    ),
                                    decoration: BoxDecoration(
                                      border: Border.all(
                                        color: Color.fromRGBO(
                                          255,
                                          107,
                                          21,
                                          0.30,
                                        ),
                                        width: 0.5,
                                      ),
                                      color: Color(0xFFFFF5ED),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          goods['jx_status'] == 2 ? '高佣' : '佣金',
                                          style: TextStyle(
                                            color: Color(0xFFFF6B15),
                                            fontSize: 10.sp,
                                            decoration: TextDecoration.none,
                                            fontWeight: FontWeight.w400,
                                          ),
                                        ),
                                        SizedBox(width: 2.w),
                                        Text(
                                          getJxRatioFromMap(goods),
                                          style: TextStyle(
                                            color: Color(0xFFFF6B15),
                                            fontSize: 12.sp,
                                            decoration: TextDecoration.none,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                        Text(
                                          '%',
                                          style: TextStyle(
                                            color: Color(0xFFFF5628),
                                            fontSize: 12.sp,
                                            decoration: TextDecoration.none,
                                            fontWeight: FontWeight.w400,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  SizedBox(width: 4.w),
                                  // 收益标签
                                  Container(
                                    height: 20.h,
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 4.w,
                                    ),
                                    decoration: BoxDecoration(
                                      border: Border.all(
                                        color: Color.fromRGBO(
                                          255,
                                          79,
                                          79,
                                          0.30,
                                        ),
                                        width: 0.5,
                                      ),
                                      color: Color(0xFFFFEFEF),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          '赚',
                                          style: TextStyle(
                                            color: Color(0xFFFF4F4F),
                                            fontSize: 10.sp,
                                            decoration: TextDecoration.none,
                                            fontWeight: FontWeight.w400,
                                          ),
                                        ),
                                        SizedBox(width: 2.w),
                                        Text(
                                          '¥',
                                          style: TextStyle(
                                            color: Color(0xFFFF4F4F),
                                            fontSize: 12.sp,
                                            decoration: TextDecoration.none,
                                            fontWeight: FontWeight.w400,
                                          ),
                                        ),
                                        Text(
                                          getJxFeeFromMap(goods),
                                          style: TextStyle(
                                            color: Color(0xFFEB3D3C),
                                            fontSize: 12.sp,
                                            decoration: TextDecoration.none,
                                            fontWeight: FontWeight.w400,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              // 操作按钮组
                              Row(
                                children: [
                                  GestureDetector(
                                    onTap: () => _onButtonClip(goods),
                                    child: Container(
                                      width: 60.w,
                                      height: 26.h,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(30),
                                        color: Color(0xFFFFFFFF),
                                        border: Border.all(
                                          color: Color(0xFF111111),
                                          width: 1,
                                        ),
                                      ),
                                      child: Center(
                                        child: Text(
                                          '自定义',
                                          style: TextStyle(
                                            color: Color(0xFF111111),
                                            fontSize: 12.sp,
                                            fontWeight: FontWeight.w500,
                                            decoration: TextDecoration.none,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  SizedBox(width: 4.w),
                                  GestureDetector(
                                    onTap: () => _onButtonClip(goods),
                                    child: Container(
                                      width: 72.w,
                                      height: 26.h,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(30),
                                        color: Color(0xFF111111),
                                      ),
                                      child: Center(
                                        child: Text(
                                          '一键快剪',
                                          style: TextStyle(
                                            color: Color(0xFFFFFFFF),
                                            fontSize: 12.sp,
                                            fontWeight: FontWeight.bold,
                                            decoration: TextDecoration.none,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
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
        }).toList(),
      ),
    );
  }
}
