import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_module/utils/tool/cx_tools.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../../routes/route_name.dart';
import 'dart:io';
import 'dart:ui';
import 'package:visibility_detector/visibility_detector.dart';
import 'package:flutter_module/utils/track_event.dart';

/// MaterialCard 组件
/// 用于展示素材卡片，每个卡片带有CheckBox，可勾选
/// [data]：卡片数据，类型为Map
/// [isChecked]：是否被选中
/// [onChanged]：选中状态变化回调
class MaterialCard extends StatefulWidget {
  final Map data;
  final bool isChecked;
  final ValueChanged<bool?> onChanged;

  const MaterialCard({
    Key? key,
    required this.data,
    required this.isChecked,
    required this.onChanged,
  }) : super(key: key);

  @override
  State<MaterialCard> createState() => _MaterialCardState();
}

class _MaterialCardState extends State<MaterialCard> {
  bool _isVisible = false;
  String get _uniqueKey => widget.data['cover_url'].toString();

  String _formatDuration(dynamic seconds) {
    if (seconds == null) return "00:00";
    int totalSeconds = int.tryParse(seconds.toString()) ?? 0;
    int minutes = totalSeconds ~/ 60;
    int remainingSeconds = totalSeconds % 60;
    return "${minutes.toString().padLeft(2, '0')}:${remainingSeconds.toString().padLeft(2, '0')}";
  }

  bool _isLocalFile(obj) {
    if (obj.containsKey('local')) {
      return true;
    } else {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return VisibilityDetector(
      key: Key(_uniqueKey),
      onVisibilityChanged: (VisibilityInfo info) {
        if (info.visibleFraction > 0 && !_isVisible) {
          setState(() {
            _isVisible = true;
          });
        }
      },
      child: Card(
      elevation: 0,
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8.r),
            child: _isLocalFile(widget.data) ? Image.file(
              File(widget.data['cover_url']),
              width: double.infinity,
              height: 149.h,
              fit: BoxFit.fill,
              errorBuilder: (context, error, stackTrace) => Container(
                color: Colors.grey[200],
                height: 149.h,
                child: Center(child: Icon(Icons.broken_image, color: Colors.grey)),
              ),
            ) : !_isVisible ? Container(
              color: Colors.grey[200],
              height: 149.h,
              width: double.infinity,
            ) : CachedNetworkImage(
              imageUrl: widget.data['cover_url'],
              width: double.infinity,
              height: 149.h,
              fit: BoxFit.fill,
              placeholder: (context, url) => Container(
                color: Colors.grey[200],
                height: 149.h,
                child: Center(child: CircularProgressIndicator()),
              ),
              errorWidget: (context, url, error) => Container(
                color: Colors.grey[200],
                height: 149.h,
                child: Center(child: Icon(Icons.broken_image, color: Colors.grey)),
              ),
            ),
          ),
          Positioned(
            bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                height: 37.h,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.vertical(
                    bottom: Radius.circular(8.r), // 保持与图片圆角一致
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: EdgeInsets.only(left: 4.w, bottom: 4.h),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(40.r),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
                          child: Container(
                            padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                            decoration: BoxDecoration(
                              color: Color.fromRGBO(0, 0, 0, 0.3),
                              borderRadius: BorderRadius.circular(40.r)
                            ),
                            child: Text(_formatDuration(widget.data['video_duration']), style: TextStyle(color: Colors.white, fontWeight: FontWeight.w500, fontSize: 10.sp)),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              )
          ),
          Container(
            width: double.infinity,
            height: 149.h,
              child: Center(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(40.r),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () {
                            // 点击播放按钮，跳转到全屏播放页面
                            try {
                              TrackEvent.report('OriginalMaterial', 'Click', 'Detail', { 'video_id': widget.data['video_url'] }, '{}');

                              print('点击播放视频，URL: ${widget.data['video_url']}');
                              Navigator.pushNamed(
                                context,
                                RouteName.fullscreenVideoPlayer,
                                arguments: {
                                  'videoUrl': widget.data['video_url'],
                                  'title': '素材预览',
                                },
                              );
                            } catch (e) {
                              print('跳转全屏播放页面失败: $e');
                              // 显示错误提示
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('播放失败: $e'),
                                  backgroundColor: Colors.red,
                                ),
                              );
                            }
                          },
                          child: Container(
                            width: 32.w,
                            height: 32.h,
                            decoration: BoxDecoration(
                              color: Color.fromRGBO(0, 0, 0, 0.3),
                              borderRadius: BorderRadius.circular(40.r)
                            ),
                            child: Center(
                              child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 24.sp),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                )
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  InkWell(
                    onTap: () => widget.onChanged?.call(!widget.isChecked),
                    child: Container(
                      padding: EdgeInsets.all(8),
                      child: SizedBox(
                        width: 16,
                        height: 16,
                        child: Material(
                          color: Colors.transparent,
                          child: Container(
                            decoration: BoxDecoration(
                              color: widget.isChecked ? const Color(0xFF4DA8FF) : const Color.fromRGBO(255, 255, 255, 0.4),
                              border: widget.isChecked
                                  ? null
                                  : Border.all(color: Colors.white, width: 1.2),
                              borderRadius: BorderRadius.circular(4.r),
                            ),
                            child: widget.isChecked
                                ? Center(
                              child: Icon(
                                Icons.check_rounded,
                                size: 12,
                                color: Colors.white,
                                weight: 800,
                              ),
                            )
                                : null,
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
      )
      )
    );
   }
}