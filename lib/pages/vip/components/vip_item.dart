import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_module/pages/vip/vip_plan.dart';
import 'dart:io' show Platform;
import 'package:flutter/painting.dart';

class GradientBoxBorder extends BoxBorder {
  const GradientBoxBorder({
    required this.gradient,
    this.width = 1.0,
  });

  final Gradient gradient;
  final double width;

  @override
  BorderSide get top => BorderSide.none;
  @override
  BorderSide get right => BorderSide.none;
  @override
  BorderSide get bottom => BorderSide.none;
  @override
  BorderSide get left => BorderSide.none;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(width);

  @override
  bool get isUniform => true;

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    TextDirection? textDirection,
    BoxShape shape = BoxShape.rectangle,
    BorderRadius? borderRadius,
  }) {
    final Paint paint = Paint()
      ..shader = gradient.createShader(rect)
      ..strokeWidth = width
      ..style = PaintingStyle.stroke;

    if (borderRadius != null) {
      canvas.drawRRect(
        borderRadius.toRRect(rect),
        paint,
      );
    } else {
      canvas.drawRect(rect, paint);
    }
  }

  @override
  ShapeBorder scale(double t) {
    return GradientBoxBorder(
      gradient: gradient,
      width: width * t,
    );
  }
}

class VipItem extends StatelessWidget {
  BoxBorder _buildGradientBorder() {
    return const GradientBoxBorder(
      gradient: LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          Color(0xFF4DA8FF),
          Color(0xFF884AFF),
        ],
      ),
      width: 1.5,
    );
  }
  final Map vipPlan;
  final bool isActive;
  final Function() onTap;

  const VipItem({
    super.key,
    required this.vipPlan,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
        onTap: onTap,
        child: Stack(
          clipBehavior: Clip.none, // 允许子组件超出边界
          children: [
            Container(
              width: (MediaQuery.of(context).size.width - 38) / 2,
              decoration: BoxDecoration(
                gradient: isActive
                    ? LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    Color(0x1A4DA8FF), // 10% opacity
                    Color(0x1A884AFF), // 10% opacity
                  ],
                )
                    : null,
                color: isActive ? null : Colors.white,
                borderRadius: BorderRadius.circular(12.r),
                border: isActive
                    ? _buildGradientBorder()
                    : Border.all(color: Color(0xFFF2F3F5), width: 1.5.w),
              ),
              padding: EdgeInsets.only(left: 16.w, right: 16.w, top: 16.h, bottom: 16.h),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    vipPlan['name'],
                    style: TextStyle(
                      color: Color(0xFF111111),
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  SizedBox(height: 12.h),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Baseline(
                        baseline: 28.sp,
                        baselineType: TextBaseline.alphabetic,
                        child: Text(
                          '¥',
                          style: TextStyle(
                            color: Color(0xFF000000),
                            fontSize: 20.sp,
                            fontWeight: FontWeight.w500,
                            height: 1,
                          ),
                        ),
                      ),
                      Text(
                        vipPlan['price'].toString(),
                        style: TextStyle(
                          color: Color(0xFF000000),
                          fontSize: 28.sp,
                          fontWeight: FontWeight.w600,
                          height: 1,
                        ),
                      ),
                      SizedBox(width: 4.w),
                      if (vipPlan['id'] == 3)
                        Baseline(
                          baseline: 28.sp,
                          baselineType: TextBaseline.alphabetic,
                          child: Text(
                            '¥${Platform.isIOS ? '984' : '828'}',
                            style: TextStyle(
                              color: Color(0xFF8E8E93),
                              fontSize: 12.sp,
                              decoration: TextDecoration.lineThrough,
                              height: 1,
                            ),
                          ),
                        )
                    ],
                  ),
                  SizedBox(height: 14.h),
                  Row(
                    children: [
                      Text(
                        vipPlan['id'] == 3 ? '获100次下载/月' : '获100次下载',
                        style: TextStyle(
                          color: Color(0xFF111111),
                          fontSize: 10.sp,
                          fontWeight: FontWeight.w400,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 6.h),
                  Row(
                    children: [
                      Text(
                        '赠',
                        style: TextStyle(
                          color: Color(0xFF111111),
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w400,
                          decoration: TextDecoration.none,
                        ),
                      ),
                      SizedBox(width: 2.w),
                      Text(
                        vipPlan['sku_benefit_relations'][1]['quantity']
                            .toString(),
                        style: TextStyle(
                          color: Color(0xFF111111),
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w400,
                          decoration: TextDecoration.none,
                        ),
                      ),
                      SizedBox(width: 2.w),
                      Text(
                        '蝉豆',
                        style: TextStyle(
                          color: Color(0xFF111111),
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w400,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (vipPlan['id'] == 3)
              Positioned(
                  right: 0.w,
                  top: 0.h,
                  child: Container(
                    width: 64.w,
                    height: 28.h,
                    decoration: BoxDecoration(
                        color: Color(0xFF1C1C1E),
                        borderRadius: BorderRadius.only(bottomLeft: Radius.circular(12.r), topRight: Radius.circular(12.r))
                    ),
                    child: Center(
                      child: ShaderMask(
                        shaderCallback: (Rect bounds) {
                          return LinearGradient(
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                            colors: [
                              Color(0xFFFFA64D), // #FFA64D
                              Color(0xFFFFE359), // #FFE359
                            ],
                            stops: [0.0795, 0.9659], // 7.95% and 96.59%
                          ).createShader(bounds);
                        },
                        child: Text(
                          '限时特惠',
                          style: TextStyle(
                            color: Colors.white, // 使用白色作为基础色，让渐变效果显示
                            fontWeight: FontWeight.w500,
                            fontSize: 12.sp,
                          ),
                        ),
                      ),
                    ),
                  )),
          ],
        )
    );
  }
}
