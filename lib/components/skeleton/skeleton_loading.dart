import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// 骨架屏加载动画
class SkeletonLoading extends StatefulWidget {
  final Widget child;
  final bool isLoading;
  final Widget? skeleton;
  final Color baseColor;
  final Color highlightColor;
  final Duration period;

  const SkeletonLoading({
    Key? key,
    required this.child,
    this.isLoading = true,
    this.skeleton,
    this.baseColor = const Color(0xFFF8F8F8), // 占位块颜色
    this.highlightColor = const Color(0xFFFFFFFF), // 高亮色为白色
    this.period = const Duration(milliseconds: 1500), // 缩短动画时间
  }) : super(key: key);

  @override
  State<SkeletonLoading> createState() => _SkeletonLoadingState();
}

class _SkeletonLoadingState extends State<SkeletonLoading>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: widget.period,
      vsync: this,
    );
    _animation = Tween<double>(
      begin: -1.0,
      end: 2.0,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOut,
    ));
    if (widget.isLoading) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(SkeletonLoading oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isLoading != oldWidget.isLoading) {
      if (widget.isLoading) {
        _controller.repeat();
      } else {
        _controller.stop();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isLoading) {
      return widget.child;
    }

    final skeleton = widget.skeleton ?? widget.child;

    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return ShaderMask(
          shaderCallback: (bounds) {
            return LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                widget.baseColor,
                widget.highlightColor,
                widget.baseColor,
              ],
              stops: [
                _animation.value - 0.3,
                _animation.value,
                _animation.value + 0.3,
              ].map((stop) => stop.clamp(0.0, 1.0)).toList(),
            ).createShader(bounds);
          },
          child: skeleton,
        );
      },
    );
  }
}

/// 骨架屏占位容器
class SkeletonContainer extends StatelessWidget {
  final double? width;
  final double? height;
  final BorderRadius? borderRadius;
  final Color color;

  const SkeletonContainer({
    Key? key,
    this.width,
    this.height,
    this.borderRadius,
    this.color = const Color(0xFFF8F8F8), // 更淡的颜色
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: borderRadius ?? BorderRadius.circular(4.r),
      ),
    );
  }
}

/// 视频卡片骨架屏
class VideoCardSkeleton extends StatelessWidget {
  final bool isShowPaddingTop;

  const VideoCardSkeleton({
    Key? key,
    this.isShowPaddingTop = true,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: isShowPaddingTop
          ? EdgeInsets.all(12.w)
          : EdgeInsets.fromLTRB(12.w, 0, 12.w, 12.w),
      decoration: const BoxDecoration(
        color: Colors.white,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 视频缩略图骨架 - 竖向长方形
          SkeletonContainer(
            width: 75.w,
            height: 100.h,
            borderRadius: BorderRadius.circular(10.r),
          ),
          SizedBox(width: 8.w),
          // 视频信息骨架
          Expanded(
            child: SizedBox(
              height: 100.h,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // 标题区域骨架 - 简化布局
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 购物图标和标题行
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SkeletonContainer(
                            width: 20.w,
                            height: 20.w,
                            borderRadius: BorderRadius.circular(4.r),
                          ),
                          SizedBox(width: 8.w),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SkeletonContainer(
                                  height: 16.h,
                                  borderRadius: BorderRadius.circular(2.r),
                                ),
                                SizedBox(height: 4.h),
                                SkeletonContainer(
                                  width: 160.w,
                                  height: 16.h,
                                  borderRadius: BorderRadius.circular(2.r),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  // 统计数据和按钮骨架 - 简化布局
                  Row(
                    children: [
                      // 统计数据区域
                      Expanded(
                        flex: 2,
                        child: Row(
                          children: [
                            // 销量
                            _buildStatColumn(),
                            SizedBox(width: 12.w),
                            // 点赞
                            _buildStatColumn(),
                            SizedBox(width: 12.w),
                            // 评论
                            _buildStatColumn(),
                          ],
                        ),
                      ),
                      // 按钮组骨架
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SkeletonContainer(
                            width: 50.w,
                            height: 24.h,
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          SizedBox(width: 6.w),
                          SkeletonContainer(
                            width: 60.w,
                            height: 24.h,
                            borderRadius: BorderRadius.circular(12.r),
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
    );
  }

  Widget _buildStatColumn() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SkeletonContainer(
          width: 24.w,
          height: 10.h,
          borderRadius: BorderRadius.circular(2.r),
        ),
        SizedBox(height: 2.h),
        SkeletonContainer(
          width: 20.w,
          height: 8.h,
          borderRadius: BorderRadius.circular(2.r),
        ),
      ],
    );
  }
}

/// 商品卡片骨架屏
class GoodsCardSkeleton extends StatelessWidget {
  final bool isShowPaddingTop;

  const GoodsCardSkeleton({
    Key? key,
    this.isShowPaddingTop = true,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        left: 12.w,
        right: 12.w,
        top: isShowPaddingTop ? 12.w : 0,
        bottom: 12.w,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 商品图片骨架 - 正方形
          SkeletonContainer(
            width: 75.w,
            height: 75.h,
            borderRadius: BorderRadius.circular(8.r),
          ),
          SizedBox(width: 12.w),
          // 商品信息骨架
          Expanded(
            child: SizedBox(
              height: 75.h,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // 商品标题骨架
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonContainer(
                        height: 14.h,
                        borderRadius: BorderRadius.circular(2.r),
                      ),
                      SizedBox(height: 4.h),
                      SkeletonContainer(
                        width: 150.w,
                        height: 14.h,
                        borderRadius: BorderRadius.circular(2.r),
                      ),
                    ],
                  ),
                  // 价格和销量骨架
                  Row(
                    children: [
                      SkeletonContainer(
                        width: 60.w,
                        height: 16.h,
                        borderRadius: BorderRadius.circular(2.r),
                      ),
                      SizedBox(width: 12.w),
                      SkeletonContainer(
                        width: 80.w,
                        height: 12.h,
                        borderRadius: BorderRadius.circular(2.r),
                      ),
                    ],
                  ),
                  // 标签和按钮骨架
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      SkeletonContainer(
                        width: 50.w,
                        height: 18.h,
                        borderRadius: BorderRadius.circular(9.r),
                      ),
                      SkeletonContainer(
                        width: 70.w,
                        height: 24.h,
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 热点卡片骨架屏
class HotCardSkeleton extends StatelessWidget {
  const HotCardSkeleton({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 15.w, vertical: 12.h),
      decoration: const BoxDecoration(
        color: Colors.white,
      ),
      child: Row(
        children: [
          // 排名图标骨架
          SkeletonContainer(
            width: 24.w,
            height: 24.h,
            borderRadius: BorderRadius.circular(12.r),
          ),
          SizedBox(width: 12.w),
          // 标题和热度骨架
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonContainer(
                  height: 16.h,
                  borderRadius: BorderRadius.circular(2.r),
                ),
                SizedBox(height: 8.h),
                Row(
                  children: [
                    SkeletonContainer(
                      width: 50.w,
                      height: 12.h,
                      borderRadius: BorderRadius.circular(2.r),
                    ),
                    SizedBox(width: 12.w),
                    SkeletonContainer(
                      width: 35.w,
                      height: 12.h,
                      borderRadius: BorderRadius.circular(2.r),
                    ),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(width: 12.w),
          // 趋势图表骨架
          SkeletonContainer(
            width: 70.w,
            height: 35.h,
            borderRadius: BorderRadius.circular(4.r),
          ),
        ],
      ),
    );
  }
}

/// 首页头部骨架屏
class HomeHeaderSkeleton extends StatelessWidget {
  const HomeHeaderSkeleton({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 375.h,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFFE8F4FD),
            Color(0xFFF0F8FF),
          ],
        ),
      ),
      child: Stack(
        children: [
          // 搜索框骨架 - 更明显的样式
          Positioned(
            top: 54.h,
            left: 12.w,
            right: 12.w,
            child: Container(
              height: 36.h,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.8),
                borderRadius: BorderRadius.circular(18.r),
                border: Border.all(
                  color: Colors.grey.withOpacity(0.3),
                  width: 1,
                ),
              ),
              child: Row(
                children: [
                  SizedBox(width: 16.w),
                  SkeletonContainer(
                    width: 20.w,
                    height: 20.w,
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: SkeletonContainer(
                      height: 16.h,
                      borderRadius: BorderRadius.circular(2.r),
                    ),
                  ),
                  SizedBox(width: 16.w),
                ],
              ),
            ),
          ),
          // 轮播图区域骨架 - 添加更多细节
          Positioned(
            top: 110.h,
            left: 12.w,
            right: 12.w,
            child: Container(
              height: 160.h,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.9),
                borderRadius: BorderRadius.circular(12.r),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 8,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Stack(
                children: [
                  // 主图片区域
                  Positioned.fill(
                    child: SkeletonContainer(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                  ),
                  // 轮播指示器
                  Positioned(
                    bottom: 12.h,
                    left: 0,
                    right: 0,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(
                        3,
                        (index) => Container(
                          margin: EdgeInsets.symmetric(horizontal: 3.w),
                          child: SkeletonContainer(
                            width: 6.w,
                            height: 6.w,
                            borderRadius: BorderRadius.circular(3.r),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // 一键快剪按钮骨架 - 添加渐变效果
          Positioned(
            bottom: 76.h,
            left: 12.w,
            right: 12.w,
            child: Container(
              height: 84.h,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Color(0xFFFF6B6B).withOpacity(0.8),
                    Color(0xFFFF8E8E).withOpacity(0.8),
                  ],
                ),
                borderRadius: BorderRadius.circular(12.r),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 8,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SkeletonContainer(
                    width: 120.w,
                    height: 20.h,
                    borderRadius: BorderRadius.circular(2.r),
                  ),
                  SizedBox(height: 8.h),
                  SkeletonContainer(
                    width: 180.w,
                    height: 16.h,
                    borderRadius: BorderRadius.circular(2.r),
                  ),
                ],
              ),
            ),
          ),
          // 功能入口骨架 - 添加图标和文字
          Positioned(
            bottom: -10.h,
            left: 12.w,
            right: 12.w,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: List.generate(
                3,
                (index) => Container(
                  width: 112.w,
                  height: 66.h,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12.r),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.08),
                        blurRadius: 6,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SkeletonContainer(
                        width: 32.w,
                        height: 32.w,
                        borderRadius: BorderRadius.circular(16.r),
                      ),
                      SizedBox(height: 8.h),
                      SkeletonContainer(
                        width: 60.w,
                        height: 12.h,
                        borderRadius: BorderRadius.circular(2.r),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 工具区域骨架屏
class ToolsSectionSkeleton extends StatelessWidget {
  const ToolsSectionSkeleton({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
      child: Container(
        height: 60.h,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8.r),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 4,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            SizedBox(width: 16.w),
            // 工具图标
            SkeletonContainer(
              width: 24.w,
              height: 24.w,
              borderRadius: BorderRadius.circular(4.r),
            ),
            SizedBox(width: 12.w),
            // 工具标题
            Expanded(
              child: SkeletonContainer(
                height: 16.h,
                borderRadius: BorderRadius.circular(2.r),
              ),
            ),
            SizedBox(width: 12.w),
            // 箭头图标
            SkeletonContainer(
              width: 16.w,
              height: 16.w,
              borderRadius: BorderRadius.circular(2.r),
            ),
            SizedBox(width: 16.w),
          ],
        ),
      ),
    );
  }
}

/// 标签页头部骨架屏
class TabsHeaderSkeleton extends StatelessWidget {
  const TabsHeaderSkeleton({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(20.r),
          topRight: Radius.circular(20.r),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: Offset(0, -2),
          ),
        ],
      ),
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 16.h),
      child: Column(
        children: [
          // 标签页按钮骨架
          Row(
            children: List.generate(
              3,
              (index) => Padding(
                padding: EdgeInsets.only(right: 24.w),
                child: Column(
                  children: [
                    SkeletonContainer(
                      width: 60.w,
                      height: 20.h,
                      borderRadius: BorderRadius.circular(2.r),
                    ),
                    SizedBox(height: 4.h),
                    // 活跃指示器
                    if (index == 0)
                      SkeletonContainer(
                        width: 20.w,
                        height: 3.h,
                        borderRadius: BorderRadius.circular(1.5.r),
                      ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(height: 16.h),
          // 筛选器骨架
          Row(
            children: [
              // 筛选按钮
              Container(
                decoration: BoxDecoration(
                  border: Border.all(
                    color: Colors.grey.withOpacity(0.3),
                    width: 1,
                  ),
                  borderRadius: BorderRadius.circular(16.r),
                ),
                child: SkeletonContainer(
                  width: 80.w,
                  height: 32.h,
                  borderRadius: BorderRadius.circular(16.r),
                ),
              ),
              SizedBox(width: 12.w),
              Container(
                decoration: BoxDecoration(
                  border: Border.all(
                    color: Colors.grey.withOpacity(0.3),
                    width: 1,
                  ),
                  borderRadius: BorderRadius.circular(16.r),
                ),
                child: SkeletonContainer(
                  width: 80.w,
                  height: 32.h,
                  borderRadius: BorderRadius.circular(16.r),
                ),
              ),
              SizedBox(width: 12.w),
              Container(
                decoration: BoxDecoration(
                  border: Border.all(
                    color: Colors.grey.withOpacity(0.3),
                    width: 1,
                  ),
                  borderRadius: BorderRadius.circular(16.r),
                ),
                child: SkeletonContainer(
                  width: 80.w,
                  height: 32.h,
                  borderRadius: BorderRadius.circular(16.r),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
