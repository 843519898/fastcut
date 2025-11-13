import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_module/utils/tool/resolve_cdn.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_module/pages/video/components/video_handle.dart';
import 'package:flutter_module/components/full_screen_loading.dart'; // 新增：引入全屏加载组件
import 'package:flutter_module/services/video.dart';
import '../../../../utils/tool/cx_tools.dart';
import 'package:flutter_module/routes/route_name.dart';
import '../../../config/app_env.dart';
import 'package:flutter_module/services/goods.dart';
import 'package:fluttertoast/fluttertoast.dart';

class ProductVideo extends StatefulWidget {
  final Map videoMergeParams; // 视频参数

  const ProductVideo({
    super.key,
    required this.videoMergeParams,
  });

  @override
  State<ProductVideo> createState() => _ProductVideoState();
}

class _ProductVideoState extends State<ProductVideo> {
  @override
  Widget build(BuildContext context) {
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: Container(
        // 添加线性渐变背景，模拟CSS中的linear-gradient(180deg, rgba(0, 0, 0, 0) 0%, rgba(0, 0, 0, 0.8) 50%)
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter, // 渐变起点为顶部
            end: Alignment.bottomCenter, // 渐变终点为底部
            colors: [
              Color.fromRGBO(0, 0, 0, 0),   // 顶部透明
              Color.fromRGBO(0, 0, 0, 1), // 底部黑色80%不透明
            ],
            stops: [0.0, 1], // 0%到50%完成渐变
          ),
        ),
        child: Padding(
          padding: EdgeInsets.only(left: 12.w, right: 103.w, top: 40.h, bottom: 12.h),
          child: Container(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.videoMergeParams['title'],
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 2, // 最多显示2行
                  overflow: TextOverflow.ellipsis, // 超出部分用省略号显示
                ),
                SizedBox(height: 8.h),
                Container(
                  padding: EdgeInsets.all(8.w),
                  decoration: BoxDecoration(
                    color: Color.fromRGBO(120, 120, 128, 0.36),
                    borderRadius: BorderRadius.circular(8.r)
                  ),
                  child: Column(
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8.r), // 设置图片圆角
                            child: Image.network(
                              widget.videoMergeParams['product']['cover'],
                              width: 32.w,
                              height: 32.h,
                              fit: BoxFit.cover, // 保证图片填满区域
                            ),
                          ),
                          SizedBox(width: 6.w),
                          Expanded(
                            child: Text(
                              widget.videoMergeParams['product']['title'],
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 10.sp,
                              ),
                              maxLines: 2, // 最多显示2行
                              overflow: TextOverflow.ellipsis, // 超出部分用省略号
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 4.h),
                      Padding(
                        padding: EdgeInsets.only(left: 38.w),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Text('高佣 ${getJxRatioFromMap(widget.videoMergeParams['product'])}%', style: TextStyle(color: Color(0xFFFF6B15), fontSize: 10.sp, fontWeight: FontWeight.w700),)
                              ],
                            ),
                            Row(
                              children: [
                                InkWell(
                                  onTap: () async{
                                    final res = await getCommonUc({
                                      'product_url': widget.videoMergeParams['product']['detail_url'],
                                      'add_source': 60,
                                      'user_id': '',
                                      'from_index': '7001',
                                    });
                                    res as Map;
                                    await Clipboard.setData(ClipboardData(text: res['data']['product_url']));
                                    Fluttertoast.showToast(
                                      msg: "复制成功",
                                      toastLength: Toast.LENGTH_SHORT,
                                      gravity: ToastGravity.CENTER,
                                      backgroundColor: Colors.black87,
                                      textColor: Colors.white,
                                    );
                                  },
                                  child: Container(
                                    width: 58.w,
                                    height: 22.h,
                                    decoration: BoxDecoration(
                                      color: Color.fromRGBO(235, 235, 245, 0.3),
                                      borderRadius: BorderRadius.circular(4.r)
                                    ),
                                    child: Center(
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Image.network(resolveCDN('@cdn?52a50bad3639'), width: 14.w, height: 14.h,),
                                          SizedBox(width: 4.w),
                                          Text('复制', style: TextStyle(color: Colors.white, fontSize: 12.sp, fontWeight: FontWeight.w500),)
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                SizedBox(width: 4.w),
                                InkWell(
                                  onTap: () {
                                    Navigator.pushNamed(
                                      context,
                                      RouteName.h5RoutePage,
                                      arguments: {'url': AppEnv.buildGoodsDetailUrl(widget.videoMergeParams['product']['product_id'])},
                                    );
                                  },
                                  child: Container(
                                    width: 70.w,
                                    height: 22.h,
                                    decoration: BoxDecoration(
                                        color: Color.fromRGBO(235, 235, 245, 0.3),
                                        borderRadius: BorderRadius.circular(4.r)
                                    ),
                                    child: Center(
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Image.network(resolveCDN('@cdn?a5b08ebdd87a'), width: 14.w, height: 14.h,),
                                          SizedBox(width: 4.w),
                                          Text('加橱窗', style: TextStyle(color: Colors.white, fontSize: 12.sp, fontWeight: FontWeight.w500),)
                                        ],
                                      ),
                                    ),
                                  ),
                                )
                              ],
                            )
                          ],
                        ),
                      )
                    ],
                  ),
                ),
                SizedBox(height: 8.h),
                Row(
                  children: [
                    Image.network(resolveCDN('@cdn?473b802c3be9'), width: 14.w, height: 14.h),
                    SizedBox(width: 4.w),
                    Text('视频预览效果，可能出现部分模糊情况', style: TextStyle(color: Color.fromRGBO(235, 235, 245, 0.6), fontSize: 10.sp))
                  ],
                )
              ],
            ),
          )
        )
      ),
    );
  }
}