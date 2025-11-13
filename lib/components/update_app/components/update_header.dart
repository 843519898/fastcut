import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import './update_instr.dart';

class UpdateHeader extends StatelessWidget {
  UpdateHeader({this.version});

  /// 最新版本号
  final String? version;
  final String headerImg = 'asset/images/updateVersion/fire_rocket.png';
  final Color strColor = Colors.white; // 文字颜色
  final double boxHeight = 180.w; // 盒子高度 - 减小高度

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: boxHeight,
      child: Stack(
        children: <Widget>[
          Container(
            margin: const EdgeInsets.only(top: 63), // 减小顶部边距
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16.r)
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start, // 左对齐
                children: <Widget>[
                  Text(
                    '发现新版本',
                    style: TextStyle(
                      color: strColor,
                      fontSize: 28.sp, // 减小字体大小
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1,
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.only(left: 3, top: 4), // 减小间距
                    child: Text(
                      version != null ? 'v$version' : '', // 最新版本号
                      style: TextStyle(
                        color: strColor,
                        fontSize: 20.sp, // 减小字体大小
                      ),
                    ),
                  ),
                ],
              ),
            )
          ),
          Positioned(
            top: 0.h,
            right: -13.w,
            child: Image(
              width: 162.w,
              height: 162.h,
              image: AssetImage(headerImg),
              fit: BoxFit.fill,
            ),
          ),
        ],
      ),
    );
  }
}
