import 'package:flutter/material.dart';
import 'package:fijkplayer/fijkplayer.dart';
import 'dart:io';
import 'dart:async'; // 添加Timer的导入
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_module/utils/native_bridge.dart';
import 'package:flutter_module/utils/tool/cx_tools.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../../models/subtitle.m.dart';
import 'components/subtitle_view.dart';
import '../../components/gradient_video_progress_bar.dart';
import 'components/menu_edit.dart';
import 'components/product_video.dart';
import 'package:flutter_module/utils/tool/resolve_cdn.dart';
import 'components/video_handle.dart';
import 'package:flutter_module/components/kj_full_screen_loading.dart'; // 新增：引入全屏加载组件
import 'package:flutter_module/services/vip.dart';
import 'package:flutter_module/services/video.dart';
import 'package:flutter_module/pages/vip/buy_vip_sheet.dart';
import 'package:flutter_module/pages/chandou_center/buy_chandou_sheet.dart';
import 'package:flutter_module/utils/tool/file_picker_util.dart';
import 'package:flutter_module/utils/douyin_sdk_manager.dart';
import 'package:flutter_module/utils/track_event.dart';
import 'package:flutter_module/components/lut_filter_widget.dart';
import '../../../routes/route_name.dart';

class EditVideoPage extends StatefulWidget {
  const EditVideoPage({super.key, required this.params});

  final params;

  @override
  State<EditVideoPage> createState() => _EditVideoPageState();
}

class _EditVideoPageState extends State<EditVideoPage> {
  FijkPlayer? _controller;
  Timer? _positionTimer; // 添加定时器变量
  bool _isPlaying = false;
  bool _showControls = true;
  bool _isInitialized = false;
  bool _hasError = false;
  String? _errorMessage;
  String url = '';
  String audioUrl = '';
  String alignment_resp = '';
  SubtitleFontConfig? _fontConfig; // 新增字体配置
  Duration _currentPosition = Duration.zero;
  Map font_default = {};
  Map videoMergeParams = {
    'videoUrl': '', // 视频本地播放链接
    'audioVideo': '',
    'material': [],
    'product': {},
    'title': '',
    'selectedRemovalp': []
  };
  final _debouncer = CxDebouncer(milliseconds: 500);
  Map _userVip = {};
  Map chandouInfo = {};
  String clipScene = '';
  int beanNumber = 0;
  String digital_model_id = '';
  int downLoadNumber = 0;
  String _currentLUTPath = '';
  String borderImage = '';
  String GIFImage = '';
  dynamic exportTime = 0;


  @override
  void initState() {
    super.initState();
    url = widget.params['videoUrl'];
    audioUrl = widget.params?['audioVideo'] ?? ''; // 这是原视频音轨，如果没有就是没值但是得存一个
    alignment_resp = widget.params?['alignment_resp'] ?? '';
    clipScene = widget.params?['clipScene'] ?? '';
    setState(() {
      print('widget.params---${widget.params}');
      digital_model_id = widget.params?['digital_model_id'] ?? ''; // 数字人id
      videoMergeParams = {
        'videoUrl': widget.params['videoUrl'], // 视频本地播放链接
        'voiceUrl': audioUrl != ''
            ? audioUrl
            : widget.params?['voiceUrl'] ?? '', // 人声音轨
        'bgmUrl': widget.params?['bgmUrl'] ?? '', // bgm音轨
        'voiceContent': (widget.params?.containsKey('voiceContent') ?? false)
            ? jsonDecode(widget.params?['voiceContent'])
            : {}, // 人声口播tts
        'bgmContent': (widget.params?.containsKey('bgmContent') ?? false)
            ? jsonDecode(widget.params?['bgmContent'])
            : {}, // 背景音乐bgm
        'material': jsonDecode(widget.params['material']),
        'product': jsonDecode(widget.params['product']),
        'subtitles': [],
        'title': widget.params?['title'] ?? '',
        'selectedRemovalp': []
      };
      initRemovalp();
    });
    if (widget.params['videoUrl'].isNotEmpty) {
      VideoHandle.getVideoDuration(widget.params['videoUrl']).then((duration) {
        print('视频时长: $duration');
        videoMergeParams['videoDuration'] = duration ?? 0;
      }).catchError((error) {
        print('获取视频时长时发生错误: $error');
      });
    }

    _initializeVideo();
    _loadSubtitles();
    _getVipInfo();
    _getDownLoadNumber(); // 获取是否有无下载次数
  }

  Future<void> initRemovalp() async {
    final fgPath = await downloadToLocal(
        'https://todobar.oss-cn-shenzhen.aliyuncs.com/video/front1.mp4',
        'front1.mp4');

    final dingAudio = await downloadToLocal(
        'https://bigdata-chanjian-live-video-prod.limayao.com/ai_clips/music3/ding.mp3?OSSAccessKeyId=LTAI5tJhEsUVAJZLJMGgErLg&Expires=4865587046&Signature=qQwj%2FNnuRjg1LeozKClOFtvMCCY%3D',
        'audio_ding.mp4');

    videoMergeParams['selectedRemovalp'] = [
      {
        'name': '画中画',
        'icon': resolveCDN('@cdn?bd3a6e012679'),
        'localUrl': fgPath
      },
      {
        'name': '特效音',
        'icon': resolveCDN('@cdn?d4a51c56b019'),
        'localUrl': dingAudio
      },
      {'name': '抽帧', 'icon': resolveCDN('@cdn?429e6994496d'), 'localUrl': ''},
      {'name': '扫光', 'icon': resolveCDN('@cdn?edf12c0817db'), 'localUrl': ''},
      {'name': 'MD5', 'icon': resolveCDN('@cdn?b68722474165'), 'localUrl': ''}
    ]; // 默认选中的去重效果
  }

  Future<void> _loadSubtitles() async {
    try {
      final alignmentData = jsonDecode(alignment_resp);
      final srtUrl = alignmentData['subtitle_srt_url'];
      setState(() {
        font_default = alignmentData['font_default'];
      });
      final fontTTF = alignmentData['font_default'];

      // 解析字体配置
      if (fontTTF != null) {
        try {
          print('font_default---------${font_default}');
          if (font_default['status'] == '-2') {
            _fontConfig = null;
          } else {
            _fontConfig = SubtitleFontConfig.fromJson(fontTTF);
          }
        } catch (e) {
          print('解析字体配置失败: $e');
        }
      }

      if (srtUrl == null || srtUrl.isEmpty) {
        print('字幕URL为空');
        return;
      }

      print('开始下载字幕文件: $srtUrl');
      final response = await http.get(Uri.parse(srtUrl));

      if (response.statusCode == 200) {
        final srtContent = utf8.decode(response.bodyBytes);
        setState(() {
          videoMergeParams['subtitles'] = Subtitle.parseSrt(srtContent);
        });
        print('字幕加载成功，共${videoMergeParams['subtitles'].length}条字幕');
      } else {
        print('字幕下载失败: ${response.statusCode}');
      }
    } catch (e) {
      print('加载字幕时发生错误: $e');
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _controller?.release();
    _debouncer.dispose();
    _positionTimer?.cancel(); // 取消定时器
    print('页面关闭事件触发------');

    // 立即取消任务，不等待异步操作
    if (_currentRemvalpTaskId != null) {
      print('正在取消任务: $_currentRemvalpTaskId');
      NativeBridge.cancelDuplicateRemovalp(_currentRemvalpTaskId!)
          .then((result) {
        print('任务取消结果: $result');
      }).catchError((error) {
        print('取消任务时发生错误: $error');
      });
    }

    // 强制关闭加载界面，不依赖异步操作
    try {
      // 直接使用强制关闭方法，避免在dispose时调用setState
      print('使用强制关闭方法清理加载界面');
      KjFullScreenLoading.forceHide();
    } catch (e) {
      print('关闭加载界面时发生错误: $e');
    }

    super.dispose();
  }

  // 新增：处理新视频路径的方法
  Future<void> _onVideoChanged(String newUrl, selectedItems) async {
    try {
      setState(() {
        videoMergeParams['material'] = jsonDecode(jsonEncode(selectedItems));
      });
      print('收到新视频路径: ' + newUrl);
      // 释放旧的controller
      if (_controller != null) {
        await _controller!.pause();
        await _controller!.release();
      }
      setState(() {
        videoMergeParams['videoUrl'] = newUrl;
        _isInitialized = false;
        _hasError = false;
        _errorMessage = null;
      });
      if (videoMergeParams['videoUrl'].isNotEmpty) {
        VideoHandle.getVideoDuration(videoMergeParams['videoUrl'])
            .then((duration) {
          print('视频时长: $duration');
          videoMergeParams['videoDuration'] = duration ?? 0;
        }).catchError((error) {
          print('获取视频时长时发生错误: $error');
        });
      }
      // 重新初始化视频
      await _initializeVideo();
    } catch (e, s) {
      print('切换新视频时出错:');
      print(e);
      print(s);
      setState(() {
        _hasError = true;
        _errorMessage = '切换新视频失败: $e';
      });
    }
  }

  // 修改后的 _onFontChanged 方法，支持动态切换字幕字体样式
  Future<void> _onFontChanged(font) async {
    try {
      if (font['id'] == '-2') {
        print('取消字幕显示');
        setState(() {
          font_default = font;
          _fontConfig = null;
        });
      } else {
        // 解析新的字体配置
        SubtitleFontConfig? newFontConfig;
        if (font != null) {
          newFontConfig = SubtitleFontConfig.fromJson(font);
        }
        setState(() {
          font_default = font;
          _fontConfig = newFontConfig;
        });
      }
    } catch (e) {
      print('切换字体配置失败: $e');
    }
  }

  Future<void> _onParamsChanged(item) async {
    setState(() {
      videoMergeParams[item['key']] = item['value'];
    });
  }

  Future<void> _onSubtitlesChanged(subtitles) async {
    try {
      print('收到新的字幕信息，开始更新字幕...');

      // 检查传入的字幕数据是否有效
      if (subtitles == null) {
        print('字幕数据为空，跳过更新');
        return;
      }

      // 如果传入的是字符串格式的SRT内容，直接解析
      if (subtitles is String) {
        print('解析SRT格式字幕内容');
        final newSubtitles = Subtitle.parseSrt(subtitles);
        setState(() {
          videoMergeParams['subtitles'] = newSubtitles;
        });
        print('字幕更新成功，共${newSubtitles.length}条字幕');
        return;
      }

      // 如果传入的是字幕对象列表
      if (subtitles is List) {
        print('处理字幕对象列表');
        List<Subtitle> newSubtitles = [];

        for (int i = 0; i < subtitles.length; i++) {
          final subtitleData = subtitles[i];

          // 处理不同的数据格式
          if (subtitleData is Map) {
            // 如果是Map格式，尝试解析为Subtitle对象
            try {
              final index = subtitleData['index'] ?? i + 1;
              final start = _parseDurationFromMap(subtitleData['start']);
              final end = _parseDurationFromMap(subtitleData['end']);
              final text = subtitleData['text'] ?? '';

              newSubtitles.add(Subtitle(
                index: index,
                start: start,
                end: end,
                text: text,
              ));
            } catch (e) {
              print('解析字幕对象失败，索引$i: $e');
            }
          } else if (subtitleData is Subtitle) {
            // 如果已经是Subtitle对象，直接添加
            newSubtitles.add(subtitleData);
          }
        }

        setState(() {
          videoMergeParams['subtitles'] = newSubtitles;
        });
        print('字幕更新成功，共${newSubtitles.length}条字幕');
        return;
      }

      print('未知的字幕数据格式: ${subtitles.runtimeType}');
    } catch (e) {
      print('更新字幕时发生错误: $e');
      // 可以在这里添加错误提示给用户
    }
  }

  /// 从Map中解析Duration对象
  Duration _parseDurationFromMap(dynamic durationData) {
    try {
      if (durationData is Duration) {
        return durationData;
      } else if (durationData is int) {
        // 如果是毫秒数
        return Duration(milliseconds: durationData);
      } else if (durationData is String) {
        // 如果是时间字符串，尝试解析
        return Subtitle.parseDuration(durationData);
      } else if (durationData is Map) {
        // 如果是包含时分秒的Map
        final hours = durationData['hours'] ?? 0;
        final minutes = durationData['minutes'] ?? 0;
        final seconds = durationData['seconds'] ?? 0;
        final milliseconds = durationData['milliseconds'] ?? 0;

        return Duration(
          hours: hours,
          minutes: minutes,
          seconds: seconds,
          milliseconds: milliseconds,
        );
      }

      // 默认返回零时长
      return Duration.zero;
    } catch (e) {
      print('解析Duration失败: $e');
      return Duration.zero;
    }
  }

  Future<void> _initializeVideo() async {
    try {
      final file = File(videoMergeParams['videoUrl']);
      if (!await file.exists()) {
        setState(() {
          _hasError = true;
          _errorMessage = '视频文件不存在';
        });
        return;
      }

      _controller = FijkPlayer();

      // 设置数据源并自动播放
      await _controller!
          .setDataSource(videoMergeParams['videoUrl'], autoPlay: true);

      // 监听播放状态变化
      _controller!.addListener(() {
        if (mounted) {
          setState(() {
            _isPlaying = _controller!.state == FijkState.started;
            // 使用正确的API获取当前播放位置
            _currentPosition = _controller!.currentPos;
            _isInitialized = _controller!.state != FijkState.idle;
          });
        }
      });

      // 添加定时器以定期更新播放位置
      _positionTimer = Timer.periodic(Duration(milliseconds: 200), (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }
        if (_controller != null && _isInitialized) {
          setState(() {
            _currentPosition = _controller!.currentPos;
          });
        }
      });

      setState(() {
        _isInitialized = true;
        _isPlaying = true;
      });
    } catch (e) {
      setState(() {
        _hasError = true;
        _errorMessage = '视频加载失败: $e';
      });
    }
  }

  void _togglePlayPause() {
    if (_controller != null && _isInitialized) {
      if (_isPlaying) {
        _controller!.pause();
      } else {
        _controller!.start();
      }
    }
  }

  void _toggleControls() {
    setState(() {
      _showControls = !_showControls;
    });
  }

  void _seekTo(Duration position) {
    _controller?.seekTo(position.inMilliseconds);
  }

  void _getDownLoadNumber() async {
    final res = await getBalanceNumber();
    res as Map;
    setState(() {
      downLoadNumber = res['total'];
    });
  }

  String? _currentRemvalpTaskId;

  Future<bool> _isCheckVip() async {
    if (downLoadNumber > 0) {
      return true;
    }
    if (_userVip['free']) {
      await BuyVipSheet.show(
        context,
        onClose: () async {
          print('关闭会员弹窗');
          _getVipInfo();
        },
        onOk: () {
          print('打开会员弹窗成功');
        },
      );
      return false;
    }
    if (chandouInfo['total'] < beanNumber) {
      await BuyChandouSheet.show(
        context,
        onClose: () async {
          print('关闭蝉豆弹窗');
          _getVipInfo();
        },
        onOk: () {
          print('打开蝉豆弹窗成功');
        },
      );
      return false;
    }

    return true;
  }

  /// 获取VIP信息
  void _getVipInfo() async {
    try {
      final res = await getUserVip();
      setState(() {
        _userVip = res as Map<String, dynamic>;
      });
      _getChanDou();
      getNeedChandou();
    } catch (e) {
      debugPrint('Error getting VIP info: $e');
    }
  }

  void _getChanDou() async {
    final res = await getUserChanDou();
    setState(() {
      chandouInfo = res as Map;
    });
  }

  void getNeedChandou() {
    try {
      // 检查 _userVip 是否为空或没有 features 字段
      if (_userVip.isEmpty || !_userVip.containsKey('features')) {
        print('用户VIP信息为空或缺少features字段');
        return;
      }

      // 获取 features 列表
      final features = _userVip['features'] as List?;
      if (features == null || features.isEmpty) {
        print('features列表为空');
        return;
      }

      // 在 features 列表中查找 code 等于 clipScene 的项
      for (final feature in features) {
        if (feature is Map &&
            feature.containsKey('code') &&
            feature['code'] == clipScene) {
          // 找到匹配的项，返回 bean_quantity
          final beanQuantity = feature['bean_quantity'];
          print(
              '找到匹配的feature: code=${feature['code']}, bean_quantity=$beanQuantity');
          setState(() {
            beanNumber = beanQuantity ?? 0;
          });
        }
      }

      // 如果没有找到匹配的项
      print('未找到code为 $clipScene 的feature项');
      return;
    } catch (e) {
      print('获取豆子数量时发生错误: $e');
      return;
    }
  }

  // 显示消息提示
  bool _isDisposed = false;

  void _showMessage(String message) {
    if (!mounted || _isDisposed) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  /// 应用 LUT 滤镜
  void _applyLUTFilter(String lutPath) {
    setState(() {
      _currentLUTPath = lutPath;
    });
    print('应用 LUT 滤镜: $lutPath，透明度: 50%');
  }

  void _onChangeLUT(time) async {
    exportTime = time;
    // 边框
    final borderItem = videoMergeParams['selectedRemovalp'].firstWhere(
            (item) => item['name'] == '边框',
        orElse: () => {'localUrl': ''}
    );
    setState(() {
      borderImage = borderItem['localUrl'];
    });

    // 贴纸
    final GIFItem = videoMergeParams['selectedRemovalp'].firstWhere(
            (item) => item['name'] == '贴纸',
        orElse: () => {'localUrl': ''}
    );
    setState(() {
      GIFImage = GIFItem['localUrl'];
    });

    // 滤镜
    final LUTItem = videoMergeParams['selectedRemovalp'].firstWhere(
            (item) => item['name'] == '滤镜',
        orElse: () => {'localUrl': ''}
    );
    final lutPath = LUTItem['localUrl'] ?? '';
    if (lutPath.isNotEmpty) {
      setState(() {
        _currentLUTPath = lutPath;
      });
      _applyLUTFilter(lutPath);
    } else {
      setState(() {
        _currentLUTPath = '';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
        resizeToAvoidBottomInset: false, // 防止内容被键盘顶起
        backgroundColor: Colors.black,
        extendBodyBehindAppBar: true,
        body: Stack(children: [
          Column(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: _toggleControls,
                  child: Stack(
                    children: [
                      // 视频播放器
                      Center(
                        child: _hasError
                            ? _buildErrorWidget()
                            : _isInitialized
                                ? Container(
                                    width: double.infinity,
                                    height: double.infinity,
                                    child: Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        Center(
                                          child: Stack(
                                            children: [
                                              LUTFilterWidget(
                                                lutPath: _currentLUTPath.isNotEmpty ? _currentLUTPath : null,
                                                intensity: 0.5,
                                                child: FijkView(
                                                  player: _controller!,
                                                  fit: FijkFit.fitWidth,
                                                  color: Colors.black,
                                                  panelBuilder: (FijkPlayer player,
                                                      FijkData data,
                                                      BuildContext context,
                                                      Size viewSize,
                                                      Rect texturePos) {
                                                    return Container(); // 返回空容器来隐藏所有控制器
                                                  },
                                                ),
                                              ),
                                              if (borderImage.isNotEmpty)
                                                Center(
                                                  child: Image.file(
                                                    File(borderImage),
                                                    fit: BoxFit.fitWidth,
                                                    height: double.infinity,
                                                  ),
                                                ),
                                              if (GIFImage.isNotEmpty)
                                                Center(
                                                  child: Image.file(
                                                    File(GIFImage),
                                                    fit: BoxFit.fitWidth,
                                                    height: double.infinity,
                                                  ),
                                                ),
                                            ],
                                          )
                                        ),
                                        // 字幕显示
                                        Positioned(
                                          bottom: 180.h, // 调整底部距离
                                          left: 0.w,
                                          right: 0.w,
                                          child: SubtitleView(
                                            subtitles:
                                                videoMergeParams['subtitles'],
                                            backgroundColor: Colors.black
                                                .withOpacity(0), // 添加半透明背景
                                            currentPosition: _currentPosition,
                                            fontSize: 24.sp,
                                            fontConfig: _fontConfig, // 传递字体配置
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                : _buildLoadingWidget(),
                      ),
                      Center(
                        child: IconButton(
                          onPressed: _togglePlayPause,
                          icon: Icon(
                            _isPlaying ? Icons.pause : Icons.play_arrow,
                            color: Colors.white,
                            size: 32,
                          ),
                        ),
                      ),
                      Positioned(
                        top: 10,
                        left: 12.w,
                        right: 19.w,
                        child: SafeArea(
                            child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            IconButton(
                              onPressed: () => Navigator.pop(context),
                              icon: const Icon(
                                Icons.arrow_back_ios,
                                color: Colors.white,
                                size: 24,
                              ),
                            ),
                            Image.network(resolveCDN('@cdn?7e7000a89826'),
                                width: 75.w)
                          ],
                        )),
                      ),
                      if (videoMergeParams['product'].containsKey('cover'))
                        ProductVideo(videoMergeParams: videoMergeParams),
                      if (digital_model_id.isEmpty)
                        MenuEdit(
                            audioVideo: audioUrl,
                            font_default: font_default,
                            subtitles: videoMergeParams['subtitles'],
                            videoMergeParams: videoMergeParams,
                            onVideoChanged: _onVideoChanged,
                            onFontChanged: _onFontChanged,
                            onParamsChanged: _onParamsChanged,
                            onSubtitlesChanged: _onSubtitlesChanged,
                            onChangeLUT: _onChangeLUT),
                    ],
                  ),
                ),
              ),
              // 添加条件判断，只在控制器初始化完成且显示控制栏时显示进度条
              if (_controller != null && _isInitialized)
                // 使用封装好的渐变色视频进度条组件
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 0),
                  child: GradientVideoProgressBar(
                    position: _controller!.currentPos,
                    duration: _controller!.value.duration,
                    buffered: Duration.zero, // FijkPlayer不直接提供buffered信息
                    onSeek: (newPosition) {
                      _seekTo(newPosition);
                    },
                    // 你可以自定义颜色等参数
                    gradientColors: const [
                      Color(0xFF4DA8FF),
                      Color(0xFF884AFF)
                    ],
                    backgroundColor: Colors.white.withOpacity(0.1),
                    bufferedColor: Colors.white.withOpacity(0.3),
                    barHeight: 8.0,
                  ),
                ),
              SafeArea(
                  top: false,
                  child: Padding(
                      padding: EdgeInsets.only(
                          left: 12.w, right: 12.w, top: 8.h, bottom: 8.h),
                      child: Row(
                        children: [
                          GestureDetector(
                              onTap: () {
                                _debouncer.run(() async {
                                  TrackEvent.report('VideoPreview', 'Click', 'Save', '', '{}');
                                  if (digital_model_id.isEmpty) {
                                    final check = await _isCheckVip();
                                    if (!check) return;
                                    
                                    // 暂停视频播放
                                    if (_controller != null && _isInitialized && _isPlaying) {
                                      _controller!.pause();
                                      setState(() {
                                        _isPlaying = false;
                                      });
                                    }
                                    
                                    Navigator.pushNamed(
                                      context,
                                      RouteName.removalpLoading,
                                      arguments: {'videoMergeParams': videoMergeParams, 'font_default': font_default, 'clipScene': clipScene, 'exportTime': exportTime,
                                        'videoDuration': videoMergeParams['videoDuration']}, //　传递参数
                                    );
                                  } else {
                                    dynamic savedVideoIdentifier = await FilePickerUtil.saveVideoToLocal(videoMergeParams['videoUrl']);
                                    if (savedVideoIdentifier != null) {
                                      print('视频已保存到相册，标识符: $savedVideoIdentifier');
                                    }
                                  }
                                });
                              },
                              child: Container(
                                  width: 120.w,
                                  height: 44.h,
                                  decoration: BoxDecoration(
                                      color: Color.fromRGBO(120, 120, 128, 0.36),
                                      borderRadius: BorderRadius.circular(8.r)),
                                  child: Center(
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        if (beanNumber != 0 && downLoadNumber == 0)
                                          Row(
                                            children: [
                                              Image.network(
                                                  resolveCDN('@cdn?fc379d695654'),
                                                  width: 14.w,
                                                  height: 14.h),
                                              SizedBox(width: 4.w),
                                              Text(beanNumber.toString(),
                                                  style: TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 16.sp,
                                                      fontWeight:
                                                          FontWeight.w500)),
                                              SizedBox(width: 8.w),
                                            ],
                                          ),
                                        Text('存本地',
                                            style: TextStyle(
                                                color: Colors.white,
                                                fontSize: 16.sp,
                                                fontWeight: FontWeight.w500)),
                                      ],
                                    ),
                                  ))),
                          SizedBox(width: 8.w),
                          Expanded(
                              child: InkWell(
                            onTap: () async {
                              _debouncer.run(() async {
                                TrackEvent.report('VideoPreview', 'Click', 'SaveAndPost', '', '{}');

                                if (digital_model_id.isEmpty) {
                                  final check = await _isCheckVip();
                                  if (!check) return;

                                  // 暂停视频播放
                                  if (_controller != null && _isInitialized && _isPlaying) {
                                    _controller!.pause();
                                    setState(() {
                                      _isPlaying = false;
                                    });
                                  }

                                  Navigator.pushNamed(
                                    context,
                                    RouteName.removalpLoading,
                                    arguments: {'videoMergeParams': videoMergeParams, 'font_default': font_default, 'clipScene': clipScene, 'exportTime': exportTime,
                                      'videoDuration': videoMergeParams['videoDuration']}, //　传递参数
                                  );
                                } else {
                                  dynamic savedVideoIdentifier = await FilePickerUtil.saveVideoToLocal(videoMergeParams['videoUrl']);
                                  if (savedVideoIdentifier != null) {
                                    print('视频已保存到相册，标识符: $savedVideoIdentifier');
                                  }
                                  await DouyinSDKManager.instance.shareVideoToDouyin(
                                    videoPathList: [savedVideoIdentifier],
                                    description: '通过蝉快剪制作的精彩视频',
                                    hashTagList: ['#蝉快剪', '#视频制作'],
                                    appTitle: videoMergeParams['title'],
                                  );
                                }
                              });
                            },
                            child: Container(
                                height: 44.h,
                                decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(8.r),
                                    // 新增线性渐变背景，方向为90度（从左到右）
                                    gradient: LinearGradient(
                                      begin: Alignment.centerLeft,
                                      end: Alignment.centerRight,
                                      colors: [
                                        Color(0xFF3F96FF), // 渐变起始色
                                        Color(0xFF753FFF), // 渐变结束色
                                      ],
                                    )),
                                child: Center(
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      if (beanNumber != 0 && downLoadNumber == 0)
                                        Row(
                                          children: [
                                            Image.network(
                                                resolveCDN('@cdn?fc379d695654'),
                                                width: 14.w,
                                                height: 14.h),
                                            SizedBox(width: 4.w),
                                            Text(beanNumber.toString(),
                                                style: TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 16.sp,
                                                    fontWeight:
                                                        FontWeight.w500)),
                                            SizedBox(width: 8.w),
                                          ],
                                        ),
                                      Text('保存并发布到抖音',
                                          style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 16.sp,
                                              fontWeight: FontWeight.w500)),
                                    ],
                                  ),
                                )),
                          ))
                        ],
                      )))
            ],
          )
        ]));
  }

  Widget _buildLoadingWidget() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(color: Colors.white),
          SizedBox(height: 16),
          Text(
            '加载视频中...',
            style: TextStyle(color: Colors.white, fontSize: 16),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorWidget() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.error_outline,
            color: Colors.red,
            size: 64,
          ),
          const SizedBox(height: 16),
          Text(
            _errorMessage ?? '视频加载失败',
            style: const TextStyle(color: Colors.white, fontSize: 16),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () {
              setState(() {
                _hasError = false;
                _errorMessage = null;
              });
              _initializeVideo();
            },
            child: const Text('重试'),
          ),
        ],
      ),
    );
  }
}
