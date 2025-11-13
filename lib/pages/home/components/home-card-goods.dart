import 'package:flutter/material.dart';
import 'package:flutter_module/utils/native_bridge.dart';
import 'package:flutter_module/utils/storage_util.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../../utils/tool/cx_tools.dart';
import '../../../routes/route_name.dart';
import '../../../config/app_env.dart';
import 'package:flutter_module/utils/track_event.dart';

import 'package:flutter_module/components/skeleton/skeleton_loading.dart';

class HomeCardGoods extends StatelessWidget {
  final List<dynamic> goodsList;
  final Function(Map<String, dynamic>) onOpenHotVideo;
  final Map searchParams;
  final bool isShowPaddingTop;
  final bool isHas100;
  final String volumeKey;

  static Widget skeleton() {
    return const GoodsCardSkeleton();
  }

  const HomeCardGoods(
      {Key? key,
      required this.goodsList,
      required this.onOpenHotVideo,
      required this.searchParams,
      this.isShowPaddingTop = true,
      this.isHas100 = false,
      this.volumeKey = 'volume'})
      : super(key: key);

  void _onButtonClip(goods) {
    TrackEvent.report('Home', 'Click', 'ProductOnekeyForCut', { 'product_id': goods['product_id_str'], }, '{}');
    onOpenHotVideo(goods);
  }

  // 自定义
  void _onManualClip(context, goods) async {
    TrackEvent.report('Home', 'Click', 'CustomizeCut', { 'product_id': goods['product_id'] }, '{}');
    final Map userInfo = await StorageUtil.getUserInfo();
    if (userInfo.containsKey('token') && userInfo['token'] != '') {
      Navigator.pushNamed(context, '/edit', arguments: {
        'product_id': goods['product_id'],
        'clipScene': 'HotProductCut'
      });
      return;
    } else {
      Navigator.pushNamed(context, RouteName.normalLogin);
    }
  }

  void _onGoDetail(goods, context) async {
    TrackEvent.report('Home', 'Click', 'ProductDetail', { 'product_id': goods['product_id'] }, '{}');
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

  String _getVolumeText() {
    if (searchParams['volume_text'] != null &&
        searchParams['volume_text'].toString().isNotEmpty) {
      return searchParams['volume_text'];
    }
    if (searchParams['rank_type'] == 1) {
      return '昨日销量';
    } else if (searchParams['rank_type'] == 2) {
      return '近3日销量';
    } else if (searchParams['rank_type'] == 3) {
      return '近7日销量';
    } else if (searchParams['rank_type'] == 4) {
      return '近90日销量';
    }
    return '昨日销量';
  }

  @override
  Widget build(BuildContext context) {
    if (goodsList.isEmpty) {
      return Container(
        padding: EdgeInsets.symmetric(vertical: 20.h),
        alignment: Alignment.center,
        child: Text(
          '暂无数据',
          style: TextStyle(
            fontSize: 14.sp,
            color: Color(0xFF999999),
          ),
        ),
      );
    }

    return Container(
      color: Colors.white,
      // padding: EdgeInsets.symmetric(horizontal: 12.w),
      child: Column(
        children: goodsList.asMap().entries.map((entry) {
          var goods = entry.value;
          return GestureDetector(
            onTap: () => _onGoDetail(goods, context),
            child: Container(
              // margin: EdgeInsets.only(bottom: 12.h),
              padding: EdgeInsets.only(
                left: 12.w,
                right: 12.w,
                top: isShowPaddingTop ? 12.w : 0,
                bottom: 24.w,
              ),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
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
                        children: [
                          Text(
                            goods['title'] ?? '',
                            style: TextStyle(
                              fontSize: 14.sp,
                              color: Color(0xFF111111),
                              fontWeight: FontWeight.w400,
                              decoration: TextDecoration.none,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          SizedBox(height: 5.h),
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
                                '${getJxPriceFromMap(goods, isHas100)}',
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xff333333),
                                  decoration: TextDecoration.none,
                                ),
                              ),
                              SizedBox(width: 8.w),
                              Text(
                                _getVolumeText(),
                                style: TextStyle(
                                  fontSize: 12.sp,
                                  fontWeight: FontWeight.w400,
                                  color: Color(0xff999999),
                                  decoration: TextDecoration.none,
                                ),
                              ),
                              SizedBox(width: 4.w),
                              Text(
                                getJxVolumeFromMap(goods, volumeKey),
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
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    height: 20.h,
                                    padding: EdgeInsets.only(
                                      left: 4.w,
                                      right: 4.w,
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
                                      borderRadius: BorderRadius.circular(
                                        4,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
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
                                  Container(
                                    height: 20.h,
                                    padding: EdgeInsets.only(
                                      left: 4.w,
                                      right: 4.w,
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
                                      borderRadius: BorderRadius.circular(
                                        4,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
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
                                          getJxFeeFromMap(goods, isHas100),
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
                              Row(
                                children: [
                                  GestureDetector(
                                    onTap: () => _onManualClip(context, goods),
                                    child: Container(
                                      width: 56.w,
                                      height: 26.h,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(
                                          30,
                                        ),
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
                                  Visibility(
                                    visible: hasSpecificTag(goods, 'custom-39'),
                                    child: GestureDetector(
                                      onTap: () => _onButtonClip(goods),
                                      child: Container(
                                        width: 70.w,
                                        height: 26.h,
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            30,
                                          ),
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
