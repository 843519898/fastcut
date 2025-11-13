import 'package:flutter/material.dart';
import 'package:flutter_module/utils/tool/resolve_cdn.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class MyChandou extends StatefulWidget {
  final Map chandouInfo;

  const MyChandou({super.key, required this.chandouInfo});

  @override
  State<MyChandou> createState() => _MyChandouState();
}

class _MyChandouState extends State<MyChandou> {
  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12.w),
      child: Container(
        color: Colors.white,
        child: Column(
          children: [
            Container(
              height: 100.h,
              padding: EdgeInsets.only(left: 16.w),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    Color(0xFFEDF6FF),
                    Color(0xFFF3EDFF),
                  ],
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '我的蝉豆',
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: Color(0xFF111111),
                      fontWeight: FontWeight.w400,
                      decoration: TextDecoration.none,
                    ),
                  ),
                  SizedBox(height: 8.h),
                  Row(
                    children: [
                      Image.network(
                        resolveCDN('@cdn?68fc1014dc5a'),
                        width: 24.w,
                        height: 24.w,
                      ),
                      SizedBox(width: 4.w),
                      Text(
                        widget.chandouInfo['total'].toString() ?? '0',
                        style: TextStyle(
                          fontSize: 28.sp,
                          color: Color(0xFF111111),
                          fontWeight: FontWeight.w600,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Container(
              height: 78.h,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(8.w),
                  bottomRight: Radius.circular(8.w),
                ),
                color: Color(0xFFF6F6F6),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Stack(
                      children: [
                        Container(
                          width: double.infinity,
                          height: 100.h,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Text(
                                widget.chandouInfo['vip'].toString(),
                                style: TextStyle(
                                  fontSize: 16.sp,
                                  color: Color(0xFF111111),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              SizedBox(width: 8.w),
                              Text(
                                '会员蝉豆',
                                style: TextStyle(
                                  fontSize: 12.sp,
                                  color: Color(0xFF111111),
                                  fontWeight: FontWeight.w400,
                                  decoration: TextDecoration.none,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  VerticalDivider(
                    color: Color(0xFFE5E6EB),
                    width: 1.w,
                    indent: 32.w,
                    endIndent: 32.w,
                  ),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          widget.chandouInfo['single'].toString(),
                          style: TextStyle(
                            fontSize: 16.sp,
                            color: Color(0xFF111111),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(width: 8.w),
                        Text(
                          '充值蝉豆',
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: Color(0xFF111111),
                            fontWeight: FontWeight.w400,
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ],
                    ),
                  ),
                  VerticalDivider(
                    color: Color(0xFFE5E6EB),
                    width: 1.w,
                    indent: 32.w,
                    endIndent: 32.w,
                  ),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          widget.chandouInfo['gift'].toString(),
                          style: TextStyle(
                            fontSize: 16.sp,
                            color: Color(0xFF111111),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(width: 8.w),
                        Text(
                          '赠送蝉豆',
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: Color(0xFF111111),
                            fontWeight: FontWeight.w400,
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
