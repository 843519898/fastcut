import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../components/kj_colors/kj_colors.dart';
import '../../routes/route_name.dart';

/// 使用教程页面
/// 包含三个tab：剪爆品教程、剪同款教程、如何获取视频链接
/// 每个tab显示对应的视频第一帧图片和播放按钮
class UseTutorialsPage extends StatefulWidget {
  final dynamic params;

  const UseTutorialsPage({Key? key, this.params}) : super(key: key);

  @override
  State<UseTutorialsPage> createState() => _UseTutorialsPageState();
}

class _UseTutorialsPageState extends State<UseTutorialsPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  
  // 教程数据
  final List<Map<String, dynamic>> _tutorials = [
    {
      'title': '剪爆品教程',
      'videoUrl': 'https://cdn-material-center.chanxuan.com/ckj/%E5%89%AA%E7%88%86%E5%93%81%E6%95%99%E7%A8%8B.mp4',
      'thumbnailUrl': 'https://cdn-material-center.chanxuan.com/ckj/%E5%89%AA%E7%88%86%E5%93%81%E6%95%99%E7%A8%8B.mp4?x-oss-process=video/snapshot,t_0,f_jpg,w_0,h_0,m_fast', // 取第1秒的截图
    },
    {
      'title': '剪同款教程',
      'videoUrl': 'https://cdn-material-center.chanxuan.com/ckj/%E5%89%AA%E5%90%8C%E6%AC%BE%E6%95%99%E7%A8%8B.mp4',
      'thumbnailUrl': 'https://cdn-material-center.chanxuan.com/ckj/%E5%89%AA%E5%90%8C%E6%AC%BE%E6%95%99%E7%A8%8B.mp4?x-oss-process=video/snapshot,t_0,f_jpg,w_0,h_0,m_fast',
    },
    {
      'title': '如何获取视频链接',
      'videoUrl': 'https://cdn-material-center.chanxuan.com/ckj/%E5%A6%82%E4%BD%95%E8%8E%B7%E5%8F%96%E8%A7%86%E9%A2%91%E9%93%BE%E6%8E%A5.mp4',
      'thumbnailUrl': 'https://cdn-material-center.chanxuan.com/ckj/%E5%A6%82%E4%BD%95%E8%8E%B7%E5%8F%96%E8%A7%86%E9%A2%91%E9%93%BE%E6%8E%A5.mp4?x-oss-process=video/snapshot,t_0,f_jpg,w_0,h_0,m_fast',
    },
  ];

  @override
  void initState() {
    super.initState();
    
    // 获取传递过来的 index 参数，设置初始选中的 tab
    int initialIndex = 0;
    if (widget.params != null && widget.params['index'] != null) {
      int passedIndex = widget.params['index'] as int;
      // 确保 index 在有效范围内
      if (passedIndex >= 0 && passedIndex < _tutorials.length) {
        initialIndex = passedIndex;
      }
    }
    
    _tabController = TabController(
      length: _tutorials.length, 
      initialIndex: initialIndex,
      vsync: this,
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  /// 跳转到视频播放页面
  void _playVideo(String videoUrl, String title) {
    Navigator.of(context).pushNamed(
      RouteName.fullscreenVideoPlayer,
      arguments: {
        'videoUrl': videoUrl,
        'title': title,
      },
    );
  }

  /// 构建顶部导航栏
  Widget _buildAppBar() {
    return AppBar(
      backgroundColor: Colors.white,
      elevation: 0,
      leading: IconButton(
        icon: Icon(Icons.arrow_back_ios, color: KJColors.color_gray_text_1, size: 20.sp),
        onPressed: () => Navigator.of(context).pop(),
      ),
      title: Text(
        '使用教程',
        style: TextStyle(
          color: KJColors.color_gray_text_1,
          fontSize: 18.sp,
          fontWeight: FontWeight.w600,
        ),
      ),
      centerTitle: true,
    );
  }

  /// 构建Tab栏
  Widget _buildTabBar() {
    return Container(
      color: Colors.white,
      child: TabBar(
        controller: _tabController,
        labelColor: KJColors.color_gray_text_1,
        unselectedLabelColor: KJColors.color_gray_text_3,
        labelStyle: TextStyle(
          fontSize: 14.sp,
          fontWeight: FontWeight.w600,
        ),
        unselectedLabelStyle: TextStyle(
          fontSize: 14.sp,
          fontWeight: FontWeight.w500,
        ),
        indicator: UnderlineTabIndicator(
          borderSide: BorderSide(
            color: Color(0xFF4DA8FF),
            width: 3.h,
          ),
          insets: EdgeInsets.symmetric(horizontal: 30.w),
        ),
        indicatorSize: TabBarIndicatorSize.label,
        tabs: _tutorials.map((tutorial) => Tab(text: tutorial['title'])).toList(),
      ),
    );
  }

  /// 构建视频预览卡片
  Widget _buildVideoPreview(Map<String, dynamic> tutorial) {
    return Container(
      margin: EdgeInsets.all(20.w),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            offset: Offset(0, 2.h),
            blurRadius: 12.r,
            spreadRadius: 0,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12.r),
        child: Stack(
          children: [
            // 视频缩略图
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: KJColors.color_gray_fill_5,
              ),
              child: Image.network(
                tutorial['thumbnailUrl'],
                fit: BoxFit.fitWidth,
                width: double.infinity,
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    height: 200.h, // 错误时给一个默认高度
                    color: KJColors.color_gray_fill_5,
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.video_library_outlined,
                            size: 48.sp,
                            color: KJColors.color_gray_text_3,
                          ),
                          SizedBox(height: 8.h),
                          Text(
                            '视频预览',
                            style: TextStyle(
                              color: KJColors.color_gray_text_3,
                              fontSize: 14.sp,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return Container(
                    height: 200.h, // 加载时给一个默认高度
                    color: KJColors.color_gray_fill_5,
                    child: Center(
                      child: CircularProgressIndicator(
                        color: KJColors.color_primary_1,
                        strokeWidth: 2.w,
                      ),
                    ),
                  );
                },
              ),
            ),
            
            // 播放按钮
            Positioned.fill(
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => _playVideo(tutorial['videoUrl'], tutorial['title']),
                  child: Center(
                    child: Container(
                      width: 72.w,
                      height: 72.w,
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.6),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.play_arrow,
                        color: Colors.white,
                        size: 36.sp,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建Tab内容
  Widget _buildTabContent() {
    return TabBarView(
      controller: _tabController,
      children: _tutorials.map((tutorial) {
        return SingleChildScrollView(
          child: Column(
            children: [
              _buildVideoPreview(tutorial),
              
              // 教程说明
              Container(
                margin: EdgeInsets.symmetric(horizontal: 20.w),
                padding: EdgeInsets.all(16.w),
                decoration: BoxDecoration(
                  color: KJColors.color_gray_fill_7,
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tutorial['title'],
                      style: TextStyle(
                        color: KJColors.color_gray_text_1,
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: 8.h),
                    Text(
                      _getTutorialDescription(tutorial['title']),
                      style: TextStyle(
                        color: KJColors.color_gray_text_3,
                        fontSize: 14.sp,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
              
              SizedBox(height: 40.h),
            ],
          ),
        );
      }).toList(),
    );
  }

  /// 获取教程描述
  String _getTutorialDescription(String title) {
    switch (title) {
      case '剪爆品教程':
        return '学习如何制作热门爆品视频，掌握剪辑技巧，让你的作品获得更多关注和播放量。';
      case '剪同款教程':
        return '跟着热门视频学剪辑，快速上手视频制作，轻松创作同款热门内容。';
      case '如何获取视频链接':
        return '详细介绍获取各平台视频链接的方法，让你能够快速找到需要的视频素材。';
      default:
        return '点击播放按钮观看详细教程视频';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: PreferredSize(
        preferredSize: Size.fromHeight(44.h),
        child: _buildAppBar(),
      ),
      body: Column(
        children: [
          _buildTabBar(),
          Expanded(
            child: _buildTabContent(),
          ),
        ],
      ),
    );
  }
}
