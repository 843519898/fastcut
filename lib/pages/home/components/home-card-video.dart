import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_module/components/skeleton/skeleton_loading.dart';
import 'package:flutter_module/utils/storage_util.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../../utils/tool/cx_tools.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../../utils/url_launcher_util.dart';
import '../../../../utils/native_bridge.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../../../config/app_env.dart';
import '../../../routes/route_name.dart';
import '../../../../utils/tool/resolve_cdn.dart';
import 'package:flutter_module/utils/track_event.dart';

/// 视频卡片主组件
class HomeCardVideo extends StatelessWidget {
  static Widget skeleton() {
    return const VideoCardSkeleton();
  }

  final List<dynamic> videoList;
  final bool needPaddingTop;
  const HomeCardVideo(
      {Key? key, required this.videoList, this.needPaddingTop = false})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    if (videoList.isEmpty) {
      return SizedBox.shrink();
    }
    return Container(
      child: Column(
        children: videoList.asMap().entries.map((entry) {
          int index = entry.key;
          dynamic video = entry.value;
          return VideoCardItem(
            video: video,
            isFirst: index == 0 && !needPaddingTop,
          );
        }).toList(),
      ),
    );
  }
}

/// 单个视频卡片项组件
class VideoCardItem extends StatelessWidget {
  final dynamic video;
  final bool isFirst;
  const VideoCardItem({Key? key, required this.video, this.isFirst = false})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: isFirst
          ? EdgeInsets.fromLTRB(12.w, 0, 12.w, 12.w)
          : EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: Colors.white,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          VideoThumbnail(video: video),
          SizedBox(width: 8.w),
          Expanded(
            child: VideoInfoSection(video: video),
          ),
        ],
      ),
    );
  }
}

/// 视频缩略图组件
class VideoThumbnail extends StatelessWidget {
  final dynamic video;
  const VideoThumbnail({Key? key, required this.video}) : super(key: key);

  void _openInAppBrowser(video, context) async {
    if (video.containsKey('aweme_info')) {
      final String awemeIdOri = video['aweme_info']['aweme_id_ori'].toString();
      await UrlLauncherUtil.openDouyinVideoInApp(awemeIdOri, context);
    }
  }

  // 格式化视频时长
  String formatDuration(dynamic duration) {
    if (duration == null) return '00:00';
    // 处理浮点数，先转换为double再取整
    double durationDouble = double.tryParse(duration.toString()) ?? 0.0;
    int totalSeconds = durationDouble.round();
    int minutes = totalSeconds ~/ 60;
    int seconds = totalSeconds % 60;
    var total =
        '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    print('duration: $total');

    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => _openInAppBrowser(video, context),
      child: SizedBox(
        width: 75.w,
        height: 100.h,
        child: Stack(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10.r),
              child: CachedNetworkImage(
                imageUrl: (video['aweme_info']['aweme_cover'] != null &&
                        video['aweme_info']['aweme_cover'].isNotEmpty)
                    ? video['aweme_info']['aweme_cover']
                    : 'https://cdn-static.chanmama.com/sub-module/static-file/6/c/a29103fab8',
                fit: BoxFit.cover,
                width: 75.w,
                height: 100.h,
                placeholder: (context, url) => Container(
                  width: 75.w,
                  height: 100.h,
                  color: Colors.grey[200],
                  child: Center(
                    child: CircularProgressIndicator(
                      color: Colors.grey[400],
                      strokeWidth: 2.0,
                    ),
                  ),
                ),
                errorWidget: (context, url, error) => Container(
                  width: 75.w,
                  height: 100.h,
                  color: Colors.grey[200],
                  child: Center(
                    child: Image.network(
                      'https://cdn-static.chanmama.com/sub-module/static-file/6/c/a29103fab8',
                      width: 24.w,
                      height: 24.h,
                    ),
                  ),
                ),
              ),
            ),
            // 居中的播放按钮
            Positioned.fill(
              child: Center(
                child: PlayButton(
                  onTap: () => _openInAppBrowser(video, context),
                ),
              ),
            ),
            // 左下角的视频时长
            Positioned(
              bottom: 4.h,
              left: 4.w,
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 2.h),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.4),
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child: Text(
                  formatDuration(video['aweme_info']?['duration']),
                  style: TextStyle(color: Colors.white, fontSize: 8.sp),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 播放按钮组件
class PlayButton extends StatelessWidget {
  final VoidCallback onTap;
  const PlayButton({Key? key, required this.onTap}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: ClipOval(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
          child: Container(
            width: 30.w,
            height: 30.w,
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.3),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.2),
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Center(
              child: Icon(
                Icons.play_arrow,
                color: Colors.white,
                size: 16.w,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 视频信息区域组件
class VideoInfoSection extends StatelessWidget {
  final dynamic video;
  const VideoInfoSection({Key? key, required this.video}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 100.h,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          VideoTitleRow(video: video),
          VideoStatsRow(video: video),
        ],
      ),
    );
  }
}

/// 视频标题行组件（包含购物图标和标题）
class VideoTitleRow extends StatelessWidget {
  final dynamic video;
  const VideoTitleRow({Key? key, required this.video}) : super(key: key);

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
    return GestureDetector(
      onTap: () => _onGoDetail(
        video.containsKey('product_info')
            ? video['product_info']
            : {'product_id': ''},
        context,
      ),
      child: RichText(
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        text: TextSpan(
          children: [
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Container(
                width: 20.w,
                height: 20.w,
                margin: EdgeInsets.only(right: 4.w),
                alignment: Alignment.center,
                child: Image.network(resolveCDN('@cdn?2f0ccf94a88d')),
              ),
            ),
            TextSpan(
              text: video['product_info']?['title'] ??
                  video['aweme_info']?['aweme_desc'] ??
                  '',
              style: TextStyle(
                color: Color(0xFF1D2129),
                fontSize: 14.sp,
                fontWeight: FontWeight.w400,
                height: 1.3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 视频统计数据行组件
class VideoStatsRow extends StatelessWidget {
  final dynamic video;
  const VideoStatsRow({Key? key, required this.video}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            StatItem(
              label: '销量',
              value: getJxVolumeFromMap(video['aweme_info'], 'product_volume'),
            ),
            SizedBox(
              width: 12.w,
            ),
            StatItem(
              label: '点赞',
              value: getNumberFloorShow(video['aweme_info']['digg_count']),
            ),
            SizedBox(
              width: 12.w,
            ),
            StatItem(
              label: '评论',
              value: getNumberFloorShow(video['aweme_info']['comment_count']),
            ),
          ],
        ),
        ActionButtonGroup(video: video),
      ],
    );
  }
}

/// 统计项组件
class StatItem extends StatelessWidget {
  final String label;
  final String value;
  const StatItem({Key? key, required this.label, required this.value})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: Color(0xFF86909C),
            fontSize: 12.sp,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: Color(0xFF4E5969),
            fontSize: 12.sp,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

/// 操作按钮组组件
class ActionButtonGroup extends StatelessWidget {
  final dynamic video;
  const ActionButtonGroup({Key? key, required this.video}) : super(key: key);

  void _onButtonClip(video, context) async {
    TrackEvent.report('Home', 'Click', 'OnekeyForCut', { 'product_id': video['product_info']['product_id'], }, '{}');
    final Map userInfo = await StorageUtil.getUserInfo();
    if (userInfo.containsKey('token') && userInfo['token'] != '') {
      Navigator.pushNamed(context, RouteName.loading, arguments: {
        'aweme_id': video['aweme_info']['aweme_id'],
        'product_id': video['product_info']['product_id'],
      });
    } else {
      NativeBridge.openUserLogin();
    }
  }

  // 自定义
  void _onManualClip(context, video) async {
    final Map userInfo = await StorageUtil.getUserInfo();
    if (userInfo.containsKey('token') && userInfo['token'] != '') {
      Navigator.pushNamed(context, '/edit', arguments: {
        'product_id': video['product_info']['product_id'],
        'clipScene': 'VideoCut'
      });
      return;
    } else {
      Navigator.pushNamed(context, RouteName.normalLogin);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        ActionButton(
          text: '自定义',
          width: 56.w,
          backgroundColor: Color(0xFFFFFFFF),
          textColor: Color(0xFF111111),
          borderColor: Color(0xFF111111),
          onTap: () => _onManualClip(context, video),
        ),
        SizedBox(width: 4.w),
        Visibility(
          visible: hasSpecificTag(video['product_info'], 'custom-39'),
          child: ActionButton(
            text: '一键快剪',
            width: 72.w,
            backgroundColor: Color(0xFF111111),
            textColor: Color(0xFFFFFFFF),
            fontWeight: FontWeight.bold,
            onTap: () => _onButtonClip(video, context),
          ),
        )

      ],
    );
  }
}

/// 操作按钮组件
class ActionButton extends StatelessWidget {
  final String text;
  final double width;
  final Color backgroundColor;
  final Color textColor;
  final Color? borderColor;
  final FontWeight? fontWeight;
  final VoidCallback onTap;

  const ActionButton({
    Key? key,
    required this.text,
    required this.width,
    required this.backgroundColor,
    required this.textColor,
    required this.onTap,
    this.borderColor,
    this.fontWeight,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: width,
        height: 26.h,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          color: backgroundColor,
          border: borderColor != null
              ? Border.all(color: borderColor!, width: 1)
              : null,
        ),
        child: Center(
          child: Text(
            text,
            style: TextStyle(
              color: textColor,
              fontSize: 12.sp,
              fontWeight: fontWeight ?? FontWeight.w500,
              decoration: TextDecoration.none,
            ),
          ),
        ),
      ),
    );
  }
}
