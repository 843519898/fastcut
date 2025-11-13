import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_module/utils/tool/resolve_cdn.dart';
import 'package:video_thumbnail/video_thumbnail.dart';
import 'package:video_player/video_player.dart';
import 'dart:io';
import 'dart:math' show pi, min;
import 'dart:async';
import 'components/video_handle.dart';
import 'package:flutter_module/utils/native_bridge.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter_module/utils/tool/file_picker_util.dart';
import 'package:flutter_module/utils/tool/cx_tools.dart';
import 'package:flutter_module/services/video.dart';
import 'package:fluttertoast/fluttertoast.dart'; // 添加fluttertoast导入
import 'package:flutter_module/utils/douyin_sdk_manager.dart';
import 'package:flutter_module/utils/track_event.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'dart:convert';

class RemovalpLoading extends StatefulWidget {
  final dynamic params;

  const RemovalpLoading({super.key, this.params});

  @override
  State<RemovalpLoading> createState() => _RemovalpLoadingState();
}

class BorderProgressPainter extends CustomPainter {
  final double progress;
  final double strokeWidth;
  final Color color;
  final double radius;

  BorderProgressPainter({
    required this.progress,
    this.strokeWidth = 2.0,
    this.color = Colors.white,
    required this.radius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;



    // 考虑边框宽度的偏移
    final offset = strokeWidth / 2;
    
    // 计算总路径长度（考虑边框宽度后的实际尺寸）
    final width = size.width - offset * 2;
    final height = size.height - offset * 2;
    final totalLength = (width - radius * 2) * 2 + (height - radius * 2) * 2 + 2 * pi * radius;
    final currentLength = totalLength * progress;

    var path = Path();
    
    // 从左上角开始（考虑偏移）
    path.moveTo(radius + offset, offset);
    
    var remainingLength = currentLength;
    
    // 上边
    if (remainingLength > 0) {
      final topLength = width - radius * 2;
      if (remainingLength >= topLength) {
        // 可以完成整个上边
        path.lineTo(size.width - radius - offset, offset);
        remainingLength -= topLength;
      } else {
        // 只能画部分上边
        final endX = radius + offset + remainingLength;
        path.lineTo(endX, offset);
        remainingLength = 0;
      }
    }
    
    // 右上角圆弧
    if (remainingLength > 0) {
      final curveLength = pi * radius / 2;
      final t = min(1.0, remainingLength / curveLength);
      
      if (t > 0) {
        path.arcTo(
          Rect.fromCircle(
            center: Offset(size.width - radius - offset, radius + offset),
            radius: radius,
          ),
          -pi / 2,
          pi / 2 * t,
          false,
        );
        remainingLength -= curveLength * t;
      }
    }
    
    // 右边
    if (remainingLength > 0) {
      final rightLength = height - radius * 2;
      if (remainingLength >= rightLength) {
        // 可以完成整个右边
        path.lineTo(size.width - offset, size.height - radius - offset);
        remainingLength -= rightLength;
      } else {
        // 只能画部分右边
        final endY = radius + offset + remainingLength;
        path.lineTo(size.width - offset, endY);
        remainingLength = 0;
      }
    }
    
    // 右下角圆弧
    if (remainingLength > 0) {
      final curveLength = pi * radius / 2;
      final t = min(1.0, remainingLength / curveLength);
      
      if (t > 0) {
        path.arcTo(
          Rect.fromCircle(
            center: Offset(size.width - radius - offset, size.height - radius - offset),
            radius: radius,
          ),
          0,
          pi / 2 * t,
          false,
        );
        remainingLength -= curveLength * t;
      }
    }
    
    // 底边
    if (remainingLength > 0) {
      final bottomLength = width - radius * 2;
      if (remainingLength >= bottomLength) {
        // 可以完成整个底边
        path.lineTo(radius + offset, size.height - offset);
        remainingLength -= bottomLength;
      } else {
        // 只能画部分底边
        final endX = size.width - radius - offset - remainingLength;
        path.lineTo(endX, size.height - offset);
        remainingLength = 0;
      }
    }
    
    // 左下角圆弧
    if (remainingLength > 0) {
      final curveLength = pi * radius / 2;
      final t = min(1.0, remainingLength / curveLength);
      
      if (t > 0) {
        path.arcTo(
          Rect.fromCircle(
            center: Offset(radius + offset, size.height - radius - offset),
            radius: radius,
          ),
          pi / 2,
          pi / 2 * t,
          false,
        );
        remainingLength -= curveLength * t;
      }
    }
    
    // 左边
    if (remainingLength > 0) {
      final leftLength = height - radius * 2;
      if (remainingLength >= leftLength) {
        // 可以完成整个左边
        path.lineTo(offset, radius + offset);
        remainingLength -= leftLength;
      } else {
        // 只能画部分左边
        final endY = size.height - radius - offset - remainingLength;
        path.lineTo(offset, endY);
        remainingLength = 0;
      }
    }
    
    // 左上角圆弧
    if (remainingLength > 0) {
      final curveLength = pi * radius / 2;
      final t = min(1.0, remainingLength / curveLength);
      
      if (t > 0) {
        path.arcTo(
          Rect.fromCircle(
            center: Offset(radius + offset, radius + offset),
            radius: radius,
          ),
          pi,
          pi / 2 * t,
          false,
        );
      }
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(BorderProgressPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}

class _RemovalpLoadingState extends State<RemovalpLoading> with TickerProviderStateMixin {
  late AnimationController _progressController;
  late Animation<double> _progressAnimation;
  String? thumbnailPath;
  int _lastLoggedProgress = -1; // 用于避免重复打印相同的进度
  double _currentProgress = 0.0; // 当前实际进度
  Map font_default = {};
  String? _currentRemvalpTaskId;
  Map videoMergeParams = {};
  String clipScene = '';
  int _videoDuration = 0; // 通过视频文件获取的实际时长（秒）
  dynamic savedVideoIdentifier = '';
  String isFromPage = '';
  Timer? _timeoutTimer; // 超时定时器
  int _predictedTime = 0; // 预计处理时间（秒）

  void _onProgressTimeout() async {

    final packageInfo = await PackageInfo.fromPlatform();
    TrackEvent.report('FailResult', 'View', 'exportVideo', {
      'content': '进度条在99%停留超过${_predictedTime + 10}秒，疑似视频处理超时', 
      'title': '视频导出超时预警',
      'predicted_time': _predictedTime,
      'actual_progress': _currentProgress,
      'app_version': packageInfo.version,
      'font_default': font_default,
      'videoMergeParams': videoMergeParams,
      'clipScene': clipScene,
      'isFromPage': isFromPage
    }, '{}');
    
    Fluttertoast.showToast(
        msg: '视频处理时间较长，请继续等待...',
        toastLength: Toast.LENGTH_LONG,
        gravity: ToastGravity.CENTER,
        timeInSecForIosWeb: 2,
        backgroundColor: Colors.black87,
        textColor: Colors.white,
        fontSize: 16.0
    );
  }

  Future<void> _generateThumbnail() async {
    try {
      final videoPath = widget.params['videoMergeParams']['videoUrl'];
      final thumbnail = await VideoThumbnail.thumbnailFile(
        video: videoPath,
        imageFormat: ImageFormat.PNG, // 改用PNG格式，无损压缩
        maxWidth: 800, // 进一步提高分辨率
        maxHeight: 1422, // 对应9:16比例
        quality: 100, // 最高质量
        timeMs: 2000, // 获取第2秒的帧，通常更稳定
      );
      setState(() {
        thumbnailPath = thumbnail;
      });
    } catch (e) {
      final packageInfo = await PackageInfo.fromPlatform();
      TrackEvent.report('FailResult', 'View', 'exportVideo', { 'content': 'Error generating thumbnail: $e', 'title': '生成缩略图失败', 'app_version': packageInfo.version }, '{}');
      print('Error generating thumbnail: $e');
    }
  }

  Future<void> _getVideoDuration() async {
    try {
      final exportTime = widget.params['exportTime'] ?? 20;
      final videoPath = videoMergeParams['videoUrl'];
      if (videoPath != null && videoPath.isNotEmpty) {

        int time = 20;

        if (exportTime == 0 || exportTime == '0') {

          setState(() {
            _videoDuration = widget.params['videoDuration'] ?? 20;
          });

          print('从视频文件获取到的时长: $_videoDuration 秒');

          time = calculatePredictedTime();
        } else {
          time = exportTime;
        }

        // 保存预计时间
        _predictedTime = time;

        print('开始时间倒计时---${time}秒');
        // 初始化动画控制器
        _progressController = AnimationController(
          vsync: this,
          duration: Duration(seconds: time),
        );

        _progressAnimation = Tween<double>(
          begin: 0.0,
          end: 0.99, // 只到99%
        ).animate(CurvedAnimation(
          parent: _progressController,
          curve: Curves.easeInOut,
        ));

        // 添加动画状态监听器
        _progressController.addStatusListener((status) {
          if (status == AnimationStatus.completed) {
            print('进度条到达99%，等待submitPropress调用');
            print('启动超时检测定时器，将在10秒后触发超时回调');
            
            // 启动超时定时器
            _timeoutTimer?.cancel(); // 确保之前的定时器被取消
            _timeoutTimer = Timer(Duration(seconds: 10), () {
              // 检查进度是否仍然小于1.0（仍在99%）
              if (_currentProgress < 1.0) {
                _onProgressTimeout();
              } else {
                print('定时器触发时进度已完成，无需执行超时回调');
              }
            });
          }
        });

        // 添加进度值监听器（必须的）
        _progressAnimation.addListener(() {
          setState(() {
            _currentProgress = _progressAnimation.value;
          });
          final progress = (_progressAnimation.value * 100).round();
          if (progress % 10 == 0 && progress != _lastLoggedProgress) {
            print('进度更新: $progress%');
            _lastLoggedProgress = progress;
          }
        });

        // 启动动画
        _progressController.forward();
      }
    } catch (e) {
      final packageInfo = await PackageInfo.fromPlatform();
      TrackEvent.report('FailResult', 'View', 'exportVideo', { 'content': 'Error getting video duration: $e', 'title': '获取视频时长失败', 'app_version': packageInfo.version }, '{}');
      // 如果获取失败，使用默认值作为后备
      setState(() {
        _videoDuration = 20; // 默认20秒
      });
    }
  }

  @override
  void initState() {
    super.initState();
    font_default = widget.params['font_default'] ?? {};
    videoMergeParams = widget.params['videoMergeParams'] ?? {};
    clipScene = widget.params['clipScene'] ?? '';
    isFromPage = widget.params['isFromPage'] ?? '';
    _generateThumbnail();
    _getVideoDuration(); // 获取视频时长
    exportVideo();
  }

  void _onProgressCompleted() {
    print('===============================');
    print('进度条已完成 100%');
    print('视频路径: ${videoMergeParams['videoUrl']}');
    print('完成时间: ${DateTime.now()}');
    print('===============================');
    
    // 在这里可以添加完成后的其他逻辑，比如：
    // - 跳转到下一个页面
    // - 显示完成提示
    // - 保存完成状态等
  }

  @override
  void dispose() {
    _timeoutTimer?.cancel(); // 清理定时器
    _progressController.dispose();
    super.dispose();
  }

  int calculatePredictedTime() {
    print(videoMergeParams['videoUrl']);
    if (_videoDuration <= 0) return 0;

    int baseTime = _videoDuration;

    // 检查是否有1:1时间的特效（画中画、滤镜、贴纸、抽帧、边框、扫光）
    List<String> oneToOneEffects = ['画中画', '滤镜', '贴纸', '抽帧', '边框', '扫光'];
    bool hasOneToOneEffect = videoMergeParams['selectedRemovalp'].any((item) =>
        oneToOneEffects.contains(item['name'])
    );

    if (hasOneToOneEffect) {
      // 如果有1:1时间的特效，时间就是原视频时间
      baseTime = _videoDuration;
    }

    // 检查变速特效，加原时间的1/10
    if (videoMergeParams['selectedRemovalp'].any((item) => item['name'] == '变速')) {
      baseTime += (_videoDuration / 10).round();
    }

    // 检查特效音，加原时间的1/10
    if (videoMergeParams['selectedRemovalp'].any((item) => item['name'] == '特效音')) {
      baseTime += (_videoDuration / 10).round();
    }

    // 如果是iOS平台，乘以2/3
    if (Platform.isIOS) {
      baseTime = (baseTime / 2).round();
    }

    return baseTime;
  }

  // 执行完这个才能让进度到100%
  void submitPropress() async {
    final currentProgressPercent = (_currentProgress * 100).round();
    print('submitPropress被调用，当前进度: $currentProgressPercent%，强制完成到100%');
    
    // 取消超时定时器
    if (_timeoutTimer != null && _timeoutTimer!.isActive) {
      _timeoutTimer!.cancel();
      print('submitPropress调用，取消超时定时器');
    }
    
    // 如果已经是100%，直接完成
    if (_currentProgress >= 1.0) {
      print('进度已经是100%，直接完成');
      _onProgressCompleted();
      return;
    }
    
    // 停止原有的动画控制器
    _progressController.stop();
    
    // 计算完成动画的持续时间，根据当前进度调整
    final remainingProgress = 1.0 - _currentProgress;
    final duration = remainingProgress > 0.5 
        ? const Duration(seconds: 1) // 如果剩余进度很多，用1秒
        : const Duration(milliseconds: 800); // 确保至少有800毫秒的动画时间
    
    // 创建一个新的动画从当前进度到100%
    final completeController = AnimationController(
      vsync: this,
      duration: duration,
    );
    
    final completeAnimation = Tween<double>(
      begin: _currentProgress,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: completeController,
      curve: Curves.easeOut,
    ));
    
    completeAnimation.addListener(() {
      setState(() {
        _currentProgress = completeAnimation.value;
      });
      print('完成动画进度: ${(_currentProgress * 100).round()}%');
    });
    
    completeController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        print('进度强制完成到100%');
        _onProgressCompleted();
        completeController.dispose();
      }
    });
    
    // 启动完成动画
    completeController.forward();
    
    // 同时强制立即设置为100%作为后备方案
    Future.delayed(Duration(milliseconds: 100), () {
      if (_currentProgress < 1.0) {
        print('动画可能没生效，强制设置为100%');
        setState(() {
          _currentProgress = 1.0;
        });
      }
    });
  }

  void exportVideo() async {

    String videoUrl = videoMergeParams['videoUrl'];

    if (isFromPage == 'removalp') {
      videoUrl = await VideoHandle.cropVideoTo9x16(videoMergeParams['videoUrl']);
    }

    if (videoUrl.isEmpty) {
      TrackEvent.report('FailResult', 'View', 'exportVideo', { 'content': 'videoUrl空--$videoUrl', 'title': 'videoUrl异常' }, '{}');
    }

    final finalVideoUrl = await _videoRemvalp(videoUrl);

    submitPropress();

    await Future.delayed(Duration(seconds: 1));

    if (finalVideoUrl != null && finalVideoUrl.isNotEmpty) {
      savedVideoIdentifier = await FilePickerUtil.saveVideoToLocal(finalVideoUrl);
      if (savedVideoIdentifier != null) {
        print('视频已保存到相册，标识符: $savedVideoIdentifier');
      }
    } else {
      Fluttertoast.showToast(
          msg: '视频处理失败，无法保存',
          toastLength: Toast.LENGTH_SHORT,
          gravity: ToastGravity.CENTER,
          timeInSecForIosWeb: 1,
          backgroundColor: Colors.black87,
          textColor: Colors.white,
          fontSize: 16.0
      );
    }
  }

  Future<String> _videoRemvalp(videoUrl) async {

    final dir = await getTemporaryDirectory();
    final outputPath = '${dir.path}/output_front_gpuimage.mp4';

    if (font_default['id'] != '-2' && font_default['id'] != null && font_default['id'] != '-1') {
      font_default['localFont'] = await copyLutAssetToLocal('asset/fonts/${font_default['id']}.ttf');
    }

    // 生成唯一任务ID
    String taskId = DateTime.now().millisecondsSinceEpoch.toString();
    _currentRemvalpTaskId = taskId;

    String result = '';
    final localWatermarkPath = await copyLutAssetToLocal('asset/images/video/watermark.png');

    try {
      result = await NativeBridge.navigateDuplicateRemovalp(
          videoUrl,
          outputPath,
          {
            'subtitles': (font_default['id'] != '-2' && font_default['id'] != null) ? videoMergeParams['subtitles'] : [],
            'font_default': font_default
          },
          videoMergeParams['selectedRemovalp'],
          taskId,
          localWatermarkPath
      );
    } catch(e) {
      TrackEvent.report('FailResult', 'View', 'exportVideo', {
        'content': 'navigateDuplicateRemovalp异常--$e',
        'title': 'navigateDuplicateRemovalp异常' ,
        'font_default': font_default,
        'subtitles': videoMergeParams['subtitles'],
        'selectedRemovalp': videoMergeParams['selectedRemovalp'],
        'localWatermarkPath': localWatermarkPath
      }, '{}');
    }

    if (result.isEmpty) {
      TrackEvent.report('FailResult', 'View', 'exportVideo', {
        'content': 'navigateDuplicateRemovalp--result空--$result',
        'title': 'navigateDuplicateRemovalp---result空' ,
        'font_default': font_default,
        'subtitles': videoMergeParams['subtitles'],
        'selectedRemovalp': videoMergeParams['selectedRemovalp'],
        'localWatermarkPath': localWatermarkPath
      }, '{}');
    }

    result = await VideoHandle.mergeVideoWithSecondAudio(result, videoUrl);

    // 检查是否被取消
    // if (_isCancelVideoRemvalp) {
    //   print('用户已取消，流程中断');
    //   return videoMergeParams['videoUrl'];
    // }

    // ----------- 新增：查找音乐项并处理叮声音频逻辑 -----------
    String? musicLocalUrl;
    try {
      final musicItem = (videoMergeParams['selectedRemovalp'] as List)
          .where((item) => item is Map && item['name'] == '特效音')
          .toList();
      if (musicItem.isNotEmpty &&
          musicItem[0]['localUrl'] != null &&
          musicItem[0]['localUrl'].toString().isNotEmpty) {
        musicLocalUrl = musicItem[0]['localUrl'];
      }
    } catch (e) {
      print('查找音乐项时发生错误: $e');
    }

    String finalVideoUrl = result; // 默认使用原视频
    if (musicLocalUrl != null && musicLocalUrl.isNotEmpty) {
      // 找到音乐项，执行叮声音频叠加
      try {
        final audioVideoUrl = await VideoHandle.addDingAudioAtRandomPosition(
            result, musicLocalUrl);
        if (audioVideoUrl != null) {
          finalVideoUrl = audioVideoUrl;
        }
      } catch (e) {
        TrackEvent.report('FailResult', 'View', 'exportVideo', {
          'content': '叮声音频叠加失败: $e',
          'title': 'addDingAudioAtRandomPosition---异常',
          'result': result,
          'musicLocalUrl': musicLocalUrl
        }, '{}');
        // 保持使用原视频
      }
    } else {
      // 没有音乐项，直接用原视频
      print('未找到音乐项，跳过叮声音频叠加逻辑');
    }
    // ----------- 叮声音频逻辑结束 -----------

    // ----------- 处理变速视频开始 -----------
    try {
      final speedItem = (videoMergeParams['selectedRemovalp'] as List)
          .where((item) => item is Map && item['name'] == '变速')
          .toList();
      if (speedItem.isNotEmpty) {
        print('找到变速选项，将视频加速1.1倍');
        final speedVideoUrl =
        await VideoHandle.speedUpVideo(finalVideoUrl, 1.1);
        if (speedVideoUrl != null) {
          finalVideoUrl = speedVideoUrl;
        }
      } else {
        print('未找到变速选项，跳过视频变速处理');
      }
    } catch (e) {
      TrackEvent.report('FailResult', 'View', 'exportVideo', {
        'content': '处理视频变速时发生错误: $e',
        'title': '处理视频变速时发生错误---异常',
        'result': result,
      }, '{}');
      print('处理视频变速时发生错误: $e');
    }
    // ----------- 处理变速视频结束 -----------

    // 保存处理后的视频到本地
    if (finalVideoUrl.isNotEmpty) {
      if (clipScene != '') {
        await getBenefitByCode({
          'code': clipScene,
        });
      }
      return finalVideoUrl;
    } else {
      return videoUrl;
    }
  }

  void _showDialog() {
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: '',
      transitionDuration: Duration(milliseconds: 300),
      pageBuilder: (context, animation, secondaryAnimation) {
        return StatefulBuilder(
          builder: (context, setState) {
            return Center(
              child: ScaleTransition(
                scale: CurvedAnimation(
                  parent: animation,
                  curve: Curves.easeOut,
                ),
                child: Container(
                  width: 313,
                  padding: EdgeInsets.only(left: 24.w, right: 24.w),
                  decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16.r)
                  ),
                  child: IntrinsicHeight(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        SizedBox(height: 24.h),
                        Text('确认取消视频导出', style: TextStyle(color: Colors.black, fontSize: 18.sp, fontWeight: FontWeight.w500, decoration: TextDecoration.none)),
                        SizedBox(height: 8.h),
                        Text('退出后视频将无法保存至本地', style: TextStyle(color: Color(0xFF636366), fontSize: 12.sp, fontWeight: FontWeight.w400, decoration: TextDecoration.none)),
                        SizedBox(height: 24.h),
                        GestureDetector(
                          onTap: () {
                            NativeBridge.cancelDuplicateRemovalp(_currentRemvalpTaskId!);
                            Navigator.of(context).pop(); // 关闭弹窗
                            Navigator.of(context).pop(); // 退出当前页面
                           },
                          child: Container(
                            width: double.infinity,
                            height: 48.h,
                            decoration: BoxDecoration(
                              color: Color(0xFF1C1C1E),
                              borderRadius: BorderRadius.circular(40.r)
                            ),
                            child: Center(
                              child: Text('确认退出', style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 16.sp,
                                  fontWeight: FontWeight.w500,
                                  decoration: TextDecoration.none
                              ),),
                            ),
                          ),
                        ),
                        SizedBox(height: 4.h,),
                        GestureDetector(
                          onTap: () {
                            Navigator.of(context).pop();
                          },
                          child: Container(
                            width: double.infinity,
                            height: 48.h,
                            color: Colors.transparent,
                            child: Center(
                              child: Text('取消', style: TextStyle(
                                  color: Color(0xFF8E8E93),
                                  fontSize: 14.sp,
                                  fontWeight: FontWeight.w500,
                                  decoration: TextDecoration.none
                              ),),
                            ),
                          ),
                        ),
                        SizedBox(height: 24.h),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        // 如果进度已经达到100%，直接允许返回
        if ((_currentProgress * 100).round() == 100) {
          return true;
        }
        _showDialog();
        return false; // 阻止默认的返回行为
      },
      child: Scaffold(
        backgroundColor: Colors.black,
      body: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SafeArea(
                top: true,
                bottom: false,
                child: GestureDetector(
                  onTap: () {
                    if ((_currentProgress * 100).round() == 100) {
                      Navigator.pop(context);
                    } else {
                      _showDialog();
                    }
                  },
                  child: Container(
                      padding: EdgeInsets.only(left: 12.w, right: 12.w),
                      height: 44.h,
                      child: Image.network(resolveCDN('@cdn?28b079475897'), width: 24.w, height: 24.h)
                  ),
                )
              ),
              Stack(
                children: [
                  Image.network(resolveCDN('@cdn?9fa025b7e1d9'), width: double.infinity),
                  Column(
                    children: [
                      Padding(
                        padding: EdgeInsets.only(top: 110.h),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Stack(
                              children: [
                                Container(
                                  width: 160.w,
                                  height: 284.h,
                                  decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(12.r),
                                      border: Border.all(
                                          width: 4.h,
                                          color: Color.fromRGBO(255, 255, 255, 0.3)
                                      )
                                  ),
                                  child: thumbnailPath != null
                                      ? ClipRRect(
                                    borderRadius: BorderRadius.circular(8.r),
                                    child: Image.file(
                                      File(thumbnailPath!),
                                      width: 160.w,
                                      height: 284.h,
                                      fit: BoxFit.cover,
                                    ),
                                  )
                                      : const Center(
                                    child: CircularProgressIndicator(),
                                  ),
                                ),
                                                                 CustomPaint(
                                   size: Size(160.w, 284.h),
                                   painter: BorderProgressPainter(
                                     progress: _currentProgress,
                                     radius: 12.r,
                                     strokeWidth: 4,
                                     color: Colors.white,
                                   ),
                                 ),
                              ],
                            )
                          ],
                        ),
                      ),
                      SizedBox(height: 24.h),
                       if ((_currentProgress * 100).round() != 100)
                       Column(
                         children: [
                           Text(
                               '视频导出中 ${(_currentProgress * 100).round()}%',
                               style: TextStyle(
                                   color: Colors.white,
                                   fontSize: 16.sp,
                                   fontWeight: FontWeight.w500
                               )
                           ),
                           SizedBox(height: 8.h),
                           Text('请保持屏幕点亮，不要锁屏或切换程序', style: TextStyle(color: Color.fromRGBO(235, 235, 245, 0.6), fontSize: 12.sp)),
                         ],
                       ) else
                         Column(
                           children: [
                             Text('已保存到本地相册',
                                 style: TextStyle(
                                     color: Color.fromRGBO(235, 235, 245, 0.6),
                                     fontSize: 12.sp,
                                     fontWeight: FontWeight.w400
                                 )
                             ),
                             SizedBox(height: 16.h),
                             GestureDetector(
                               onTap: () async {
                                 await DouyinSDKManager.instance
                                     .shareVideoToDouyin(
                                   videoPathList: [savedVideoIdentifier],
                                   description: '通过蝉快剪制作的精彩视频',
                                   hashTagList: ['#蝉快剪', '#视频制作'],
                                   appTitle: videoMergeParams['title'],
                                 );
                               },
                               child: Container(
                                 width: 168.w,
                                 height: 40.h,
                                 decoration: BoxDecoration(
                                     borderRadius: BorderRadius.circular(40.r),
                                     // 新增线性渐变背景，方向为90度（从左到右）
                                     gradient: LinearGradient(
                                       begin: Alignment.centerLeft,
                                       end: Alignment.centerRight,
                                       colors: [
                                         Color(0xFF3F96FF), // 渐变起始色
                                         Color(0xFF753FFF), // 渐变结束色
                                       ],
                                     )
                                 ),
                                 child: Center(
                                   child: Text('发布至抖音', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w500, fontSize: 14.sp),),
                                 ),
                               ),
                             )
                           ],
                         )
                    ],
                  )
                ],
              ),
            ],
          )
        ],
      ),
      ),
    );
  }
}