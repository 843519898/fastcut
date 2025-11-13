import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_module/utils/storage_util.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../utils/tool/cx_tools.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../utils/url_launcher_util.dart';
import '../../../utils/native_bridge.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../../../config/app_env.dart';
import '../../../routes/route_name.dart';
import '../../../utils/tool/resolve_cdn.dart';

/// 搜索页面视频卡片组件
class SearchVideoCard extends StatelessWidget {
  final List<dynamic> videoList;

  const SearchVideoCard({Key? key, required this.videoList}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    if (videoList.isEmpty) {
      return SizedBox.shrink();
    }

    return Container(
      color: Colors.white,
      child: Column(
        children: videoList.asMap().entries.map((entry) {
          int index = entry.key;
          dynamic video = entry.value;
          return SearchVideoCardItem(
            video: video,
            isFirst: index == 0,
          );
        }).toList(),
      ),
    );
  }
}

/// 搜索页面单个视频卡片项组件
class SearchVideoCardItem extends StatelessWidget {
  final dynamic video;
  final bool isFirst;

  const SearchVideoCardItem(
      {Key? key, required this.video, this.isFirst = false})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(
            color: Color(0xFFF5F5F5),
            width: 1,
          ),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SearchVideoThumbnail(video: video),
          SizedBox(width: 8.w),
          Expanded(
            child: SearchVideoInfoSection(video: video),
          ),
        ],
      ),
    );
  }
}

/// 搜索页面视频缩略图组件
class SearchVideoThumbnail extends StatelessWidget {
  final dynamic video;

  const SearchVideoThumbnail({Key? key, required this.video}) : super(key: key);

  /// 打开抖音视频
  void _openInAppBrowser(video, context) async {
    if (video.containsKey('aweme_info')) {
      final String awemeIdOri = video['aweme_info']['aweme_id_ori'].toString();
      await UrlLauncherUtil.openDouyinVideoInApp(awemeIdOri, context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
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
        SearchPlayButton(
          onTap: () => _openInAppBrowser(video, context),
        ),
      ],
    );
  }
}

/// 搜索页面播放按钮组件
class SearchPlayButton extends StatelessWidget {
  final VoidCallback onTap;

  const SearchPlayButton({Key? key, required this.onTap}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: 4,
      left: 4,
      child: GestureDetector(
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20.w),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
            child: Container(
              width: 24.w,
              height: 24.w,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.2),
                    blurRadius: 6,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Container(
                width: 12.w,
                height: 12.w,
                alignment: Alignment.center,
                child: Image.network(
                  resolveCDN('@cdn?cc3febf2c2ed'),
                  width: 12.w,
                  height: 12.w,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 搜索页面视频信息区域组件
class SearchVideoInfoSection extends StatelessWidget {
  final dynamic video;

  const SearchVideoInfoSection({Key? key, required this.video})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 100.h,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          SearchVideoTitleRow(video: video),
          SearchVideoStatsRow(video: video),
        ],
      ),
    );
  }
}

/// 搜索页面视频标题行组件（包含购物图标和标题）
class SearchVideoTitleRow extends StatelessWidget {
  final dynamic video;

  const SearchVideoTitleRow({Key? key, required this.video}) : super(key: key);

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
    return GestureDetector(
      onTap: () => _onGoDetail(
        video.containsKey('product_info')
            ? video['product_info']
            : {'product_id': ''},
        context,
      ),
      child: RichText(
        maxLines: 3,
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

/// 搜索页面视频统计数据行组件
class SearchVideoStatsRow extends StatelessWidget {
  final dynamic video;

  const SearchVideoStatsRow({Key? key, required this.video}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: [
        SearchStatItem(
          label: '销量',
          value: getNumberFloorShow(video['aweme_info']['product_volume']),
        ),
        SearchStatItem(
          label: '点赞',
          value: getNumberFloorShow(video['aweme_info']['digg_count']),
        ),
        SearchStatItem(
          label: '评论',
          value: getNumberFloorShow(video['aweme_info']['comment_count']),
        ),
        SearchActionButtonGroup(video: video),
      ],
    );
  }
}

/// 搜索页面统计项组件
class SearchStatItem extends StatelessWidget {
  final String label;
  final String value;

  const SearchStatItem({Key? key, required this.label, required this.value})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Column(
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

/// 搜索页面操作按钮组组件
class SearchActionButtonGroup extends StatelessWidget {
  final dynamic video;

  const SearchActionButtonGroup({Key? key, required this.video})
      : super(key: key);

  /// 处理一键快剪按钮点击
  void _onButtonClip(video) async {
    final Map userInfo = await StorageUtil.getUserInfo();
    if (userInfo.containsKey('token') && userInfo['token'] != '') {
      NativeBridge.navigateToNativePage(
        '${AppEnv.h5BaseUrl}/h5/kj/loading?is_navi=0&aweme_id=${video['aweme_info']['aweme_id']}&aweme_type=1&clipScene=SameStyleCut',
      ).then((success) {
        if (!success) {
          Fluttertoast.showToast(
            msg: "跳转原生失败",
            toastLength: Toast.LENGTH_SHORT,
            gravity: ToastGravity.CENTER,
            timeInSecForIosWeb: 1,
            backgroundColor: Colors.black54,
            textColor: Colors.white,
            fontSize: 16.0,
          );
        }
      });
    } else {
      NativeBridge.openUserLogin();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SearchActionButton(
          text: '自定义',
          width: 60.w,
          backgroundColor: Color(0xFFFFFFFF),
          textColor: Color(0xFF111111),
          borderColor: Color(0xFF111111),
          onTap: () => _onButtonClip(video),
        ),
        SizedBox(width: 8.w),
        SearchActionButton(
          text: '一键快剪',
          width: 72.w,
          backgroundColor: Color(0xFF111111),
          textColor: Color(0xFFFFFFFF),
          fontWeight: FontWeight.bold,
          onTap: () => _onButtonClip(video),
        ),
      ],
    );
  }
}

/// 搜索页面操作按钮组件
class SearchActionButton extends StatelessWidget {
  final String text;
  final double width;
  final Color backgroundColor;
  final Color textColor;
  final Color? borderColor;
  final FontWeight? fontWeight;
  final VoidCallback onTap;

  const SearchActionButton({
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
