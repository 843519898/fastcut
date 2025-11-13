import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fijkplayer/fijkplayer.dart';
import 'package:flutter_module/pages/video/components/removalp/removalp_edit_dialog.dart';
import 'package:flutter_module/pages/video/components/video_handle.dart';
import 'package:flutter_module/components/lut_filter_widget.dart';
import 'package:flutter_module/utils/tool/cx_tools.dart';
import 'package:flutter/services.dart';
import '../../../routes/route_name.dart';

class Removalp extends StatefulWidget {
  final dynamic params;

  const Removalp({super.key, this.params});

  @override
  State<Removalp> createState() => _RemovalpState();
}

class _RemovalpState extends State<Removalp> with WidgetsBindingObserver {
  late final FijkPlayer player;
  List selectedRemovalp = [];
  String borderImage = '';
  String GIFImage = '';
  String _processedVideoPath = '';
  String _currentLUTPath = '';
  double _lutIntensity = 0.5; // 默认设置为50%透明度
  int videoDuration = 0;
  final _debouncer = CxDebouncer(milliseconds: 500);
  bool _isCancelVideoRemvalp = false;
  String? _currentRemvalpTaskId;

  /// 应用 LUT 滤镜
  void _applyLUTFilter(String lutPath) {
    setState(() {
      _currentLUTPath = lutPath;
      _lutIntensity = 0.5; // 应用滤镜时也使用50%透明度
    });
    print('应用 LUT 滤镜: $lutPath，透明度: 50%');
  }

  /// 移除 LUT 滤镜
  void _removeLUTFilter() {
    setState(() {
      _currentLUTPath = '';
      _lutIntensity = 0.0;
    });
    print('移除 LUT 滤镜');
  }

  /// 调整 LUT 强度
  void _adjustLUTIntensity(double intensity) {
    setState(() {
      _lutIntensity = intensity;
    });
    print('调整 LUT 强度: $intensity');
  }

  @override
  void initState() {
    super.initState();
    player = FijkPlayer();
    if (widget.params['videoUrl'].isNotEmpty) {
      print('开始获取视频时长，videoUrl: ${widget.params['videoUrl']}');
      VideoHandle.getVideoDuration(widget.params['videoUrl']).then((duration) {
        print('设置视频时长: $duration');
        setState(() {
          videoDuration = duration;
        });
      }).catchError((error) {
        print('获取视频时长时发生错误: $error');
      });
    }

    player.setDataSource(widget.params['videoUrl'], autoPlay: true);

  }

  @override
  void dispose() {
    player.release();
    // 清理处理后的视频文件
    if (_processedVideoPath.isNotEmpty) {
      File(_processedVideoPath).delete().catchError((e) => print('删除临时文件失败: $e'));
    }
    _debouncer.dispose();
    super.dispose();
  }

  // void initVideo() async {
  //   try {
  //     final croppedVideoPath = await VideoHandle.cropVideoTo9x16(widget.params['videoUrl']);
  //   } catch (e) {
  //     print('视频裁剪失败，使用原始视频: $e');
  //   }
  // }

  Future<void> _videoRemvalp(time) async {

    player.pause();

    Navigator.pushNamed(
      context,
      RouteName.removalpLoading,
      arguments: {'videoMergeParams': {
        'videoUrl': widget.params['videoUrl'],
        'selectedRemovalp': selectedRemovalp,
        'subtitles': [],
        'title': ''
      }, 'font_default': { 'id': '-2' }, 'exportTime': time, 'isFromPage': 'removalp', 'clipScene': '',
      'videoDuration': videoDuration}, //　传递参数
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Column(
        children: [
          // 顶部安全区域
          SizedBox(height: MediaQuery.of(context).padding.top),
          // 标题栏
          Container(
            height: 44.h,
            padding: EdgeInsets.symmetric(horizontal: 16.w),
            child: Row(
              children: [
                // 返回按钮
                GestureDetector(
                  onTap: () => Navigator.of(context).pop(),
                  child: Container(
                    width: 40.w,
                    height: 40.w,
                    alignment: Alignment.center,
                    child: Icon(
                      Icons.arrow_back_ios_new,
                      size: 18.w,
                      color: Colors.white,
                    ),
                  ),
                ),
                // 标题
                Expanded(
                  child: Center(
                    child: Text(
                      '视频去重',
                      style: TextStyle(
                        fontSize: 18.sp,
                        fontWeight: FontWeight.w500,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                // 右侧占位，保持标题居中
                SizedBox(width: 40.w),
              ],
            ),
          ),
          Expanded(
            child: AspectRatio(
              aspectRatio: 9 / 16, // 竖屏9:16比例
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // 使用 LUT 滤镜包装视频播放器
                  LUTFilterWidget(
                    lutPath: _currentLUTPath.isNotEmpty ? _currentLUTPath : null,
                    intensity: _lutIntensity,
                    child: FijkView(
                      player: player,
                      color: Colors.black,
                      fit: FijkFit.cover, // 使用cover模式，确保填满显示区域并居中裁切
                      panelBuilder: (FijkPlayer player, FijkData data, BuildContext context, Size viewSize, Rect texturePos) {
                        return Container(); // 返回空容器来隐藏所有控制器
                      },
                    ),
                  ),
                  if (borderImage.isNotEmpty)
                    Center(
                      child: Image.file(
                        File(borderImage),
                        fit: BoxFit.fitHeight,
                        height: double.infinity,
                      ),
                    ),
                  if (GIFImage.isNotEmpty)
                    Center(
                      child: Image.file(
                        File(GIFImage),
                        fit: BoxFit.fitHeight,
                        height: double.infinity,
                      ),
                    ),
                ],
              ),
            ),
          ),
          Container(
             padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
             child: Row(
               children: [
                 // 播放/暂停按钮
                 ValueListenableBuilder<FijkValue>(
                   valueListenable: player,
                   builder: (context, value, child) {
                     return GestureDetector(
                       onTap: () {
                         if (player.state == FijkState.started) {
                           player.pause();
                         } else {
                           player.start();
                         }
                       },
                       child: Container(
                         width: 40.w,
                         height: 40.w,
                         alignment: Alignment.center,
                         child: Icon(
                           player.state == FijkState.started ? Icons.pause : Icons.play_arrow,
                           color: Colors.white,
                           size: 24.w,
                         ),
                       ),
                     );
                   },
                 ),
                 SizedBox(width: 8.w),
                 // 当前播放时间
                 StreamBuilder<Duration>(
                   stream: player.onCurrentPosUpdate,
                   initialData: const Duration(),
                   builder: (context, snapshot) {
                     final position = snapshot.data?.inMilliseconds ?? 0;
                     final minutes = (position / 1000 / 60).floor();
                     final seconds = ((position / 1000) % 60).floor();
                     return Text(
                       '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}',
                       style: TextStyle(
                         color: Colors.white,
                         fontSize: 14.sp,
                       ),
                     );
                   },
                 ),
                 SizedBox(width: 8.w),
                 // 进度条
                 Expanded(
                   child: StreamBuilder<Duration>(
                     stream: player.onCurrentPosUpdate,
                     initialData: const Duration(),
                     builder: (context, snapshot) {
                       final position = snapshot.data?.inMilliseconds ?? 0;
                       final duration = player.value.duration.inMilliseconds;
                       return SliderTheme(
                         data: SliderThemeData(
                           trackHeight: 2.h,
                           thumbShape: RoundSliderThumbShape(enabledThumbRadius: 6.r),
                           overlayShape: RoundSliderOverlayShape(overlayRadius: 12.r),
                           activeTrackColor: Colors.white,
                           inactiveTrackColor: Colors.white.withOpacity(0.3),
                           thumbColor: Colors.white,
                           overlayColor: Colors.white.withOpacity(0.3),
                         ),
                         child: Slider(
                           value: duration > 0 ? position / duration : 0,
                           onChanged: (value) {
                             final targetPos = (duration * value).toInt();
                             player.seekTo(targetPos);
                           },
                         ),
                       );
                     },
                   ),
                 ),
                 SizedBox(width: 8.w),
                 // 总时长
                 StreamBuilder<Duration>(
                   stream: player.onCurrentPosUpdate,
                   initialData: const Duration(),
                   builder: (context, snapshot) {
                     final duration = player.value.duration.inMilliseconds;
                     final minutes = (duration / 1000 / 60).floor();
                     final seconds = ((duration / 1000) % 60).floor();
                     return Text(
                       '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}',
                       style: TextStyle(
                         color: Colors.white,
                         fontSize: 14.sp,
                       ),
                     );
                   },
                 ),
               ],
             ),
           ),
          Container(
            decoration: BoxDecoration(
              color: Color(0xFF1C1C1E)
            ),
            child: RemovalpEditDialog(selectedRemovalp: selectedRemovalp, isShowUpload: true, videoDuration: videoDuration, onSelectedItemChange: (selectedItem, name) async {
              setState(() {
                selectedRemovalp = selectedItem;
              });
              print(selectedRemovalp);
              print(name);
              if (name == '边框') {
                final borderItem = selectedRemovalp.firstWhere(
                  (item) => item['name'] == '边框',
                  orElse: () => {'localUrl': ''}
                );
                setState(() {
                  borderImage = borderItem['localUrl'];
                });
              }
              if (name == '贴纸') {
                final GIFItem = selectedRemovalp.firstWhere(
                    (item) => item['name'] == '贴纸',
                    orElse: () => {'localUrl': ''}
                );
                setState(() {
                  GIFImage = GIFItem['localUrl'];
                });
              }
              if (name == '滤镜') {
                final LUTItem = selectedRemovalp.firstWhere(
                  (item) => item['name'] == '滤镜',
                  orElse: () => {'localUrl': ''}
                );
                final lutPath = LUTItem['localUrl'] ?? '';
                if (lutPath.isNotEmpty) {
                  setState(() {
                    _currentLUTPath = lutPath;
                    _lutIntensity = 0.5; // 选择滤镜时设置为50%透明度
                  });
                  _applyLUTFilter(lutPath);
                } else {
                  _removeLUTFilter();
                  print('移除 LUT 滤镜');
                }
              }
            }, onUploadVideo: (time) {
              print(selectedRemovalp);
              _debouncer.run(() async {
                await _videoRemvalp(time);
              });
            }),
          )
        ],
      ),
    );
  }
}
