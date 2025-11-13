import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// AnimatedTabBar
/// 一个带有滑动动画横线的Tab组件，支持两个选项（视频、图文），可复用。
/// [selectedIndex] 当前选中的tab下标（0或1）
/// [onTabChanged] 切换tab时的回调，返回新的index
class AnimatedTabBar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onTabChanged;

  const AnimatedTabBar({
    Key? key,
    required this.selectedIndex,
    required this.onTabChanged,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    // 计算单个Tab的宽度
    final tabWidth = 85.0;
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        children: [
          // Tab标题栏容器，用于定位滑动横线
          Container(
            height: 40.h,
            child: Stack(
              children: [
                // Tab按钮
                Row(
                  children: [
                    // 视频Tab
                    InkWell(
                      onTap: () {
                        print('点击视频Tab，当前index: $selectedIndex'); // 调试日志
                        if (selectedIndex != 0) {
                          print('切换到视频Tab'); // 调试日志
                          onTabChanged(0);
                        }
                      },
                      child: Container(
                        height: 40.h,
                        padding: EdgeInsets.only(left: 12.w, right: 12.w),
                        color: Colors.transparent, // 添加透明背景确保点击区域可见
                        child: Center(
                          child: Text(
                            '视频素材',
                            style: TextStyle(
                              color: selectedIndex == 0 ? Colors.black : Color(0xFF86909C),
                              fontSize: 16.sp,
                              fontWeight: selectedIndex == 0 ? FontWeight.w500 : FontWeight.w400,
                            ),
                          ),
                        ),
                      ),
                    ),
                    // 图文Tab
                    InkWell(
                      onTap: () {
                        print('点击图文Tab，当前index: $selectedIndex'); // 调试日志
                        if (selectedIndex != 1) {
                          print('切换到图文Tab'); // 调试日志
                          onTabChanged(1);
                        }
                      },
                      child: Container(
                        height: 40.h,
                        padding: EdgeInsets.only(left: 12.w, right: 12.w),
                        color: Colors.transparent, // 添加透明背景确保点击区域可见
                        child: Center(
                          child: Text(
                            '图文素材',
                            style: TextStyle(
                              color: selectedIndex == 1 ? Colors.black : Color(0xFF86909C),
                              fontSize: 16.sp,
                              fontWeight: selectedIndex == 1 ? FontWeight.w500 : FontWeight.w400,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                // 滑动横线动画
                Positioned(
                  bottom: 0,
                  child: AnimatedContainer(
                    duration: Duration(milliseconds: 300),
                    curve: Curves.easeInOut,
                    width: tabWidth,
                    height: 2.h,
                    margin: EdgeInsets.only(
                      left: selectedIndex == 0 ? 0 : tabWidth,
                    ),
                    decoration: BoxDecoration(
                      color: Color(0xFF4DA8FF),
                      borderRadius: BorderRadius.circular(1.r),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 8.h)
        ],
      ),
    );
  }
} 