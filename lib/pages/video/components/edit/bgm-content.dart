import 'package:flutter/material.dart';
import 'package:flutter_module/routes/routes_change.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../../utils/tool/resolve_cdn.dart';
import 'package:flutter_module/services/video.dart';
import 'package:just_audio/just_audio.dart';
import 'package:flutter_module/pages/video/components/edit/bgm_select_dialog.dart';

class BgmContent extends StatefulWidget {
  const BgmContent({super.key});

  @override
  State<BgmContent> createState() => BgmContentState();
}

class BgmContentState extends State<BgmContent> {
  int selectedStatus = 0; // 当前选中的索引，-1表示未选中
  List VoiceList = [];
  AudioPlayer? _audioPlayer; // 音频播放器
  int? _currentlyPlayingIndex; // 当前正在播放的索引
  bool _isLoading = false; // 加载状态
  Map selectedVoiceItem = {};

  @override
  void initState() {
    super.initState();
    _initAudioPlayer();
    getBgmApi();
  }

  @override
  void dispose() {
    _audioPlayer?.dispose(); // 释放音频播放器资源
    super.dispose();
  }

  Map getSelectItem() {
    return selectedVoiceItem;
  }

  /// 初始化音频播放器
  void _initAudioPlayer() {
    try {
      _audioPlayer = AudioPlayer();
      print('✅ 音频播放器初始化成功');
    } catch (e) {
      print('❌ 音频播放器初始化失败: $e');
    }
  }

  void getBgmApi() async {
    try {
      setState(() {
        _isLoading = true;
      });
      final res = await getBgmList({'category_id': 5, 'size': 100});
      res as Map;

      setState(() {
        VoiceList = [
          {
            'name': '无音乐',
            'id': -1,
          },
          ...res['data']['list'] ?? []
        ];
        _isLoading = false;
      });

      print('✅ 人声列表获取成功，共${VoiceList.length}个');
    } catch (e) {
      print('❌ 获取人声列表失败: $e');
      setState(() {
        VoiceList = [];
        _isLoading = false;
      });
    }
  }

  /// 播放或停止音频
  Future<void> _playOrStopAudio(Map voiceItem, int index) async {
    try {
      print('🎵 开始处理音频播放: ${voiceItem['name']}, 索引: $index');

      // 如果点击的是当前正在播放的音频，停止播放
      if (_currentlyPlayingIndex == index) {
        print('🔄 停止当前播放的音频: ${voiceItem['name']}');
        await _audioPlayer?.stop();
        setState(() {
          _currentlyPlayingIndex = null;
          selectedStatus = index; // 保持选中状态
        });
        return;
      }

      // 更新选中状态
      setState(() {
        selectedStatus = index;
        selectedVoiceItem = voiceItem;
      });

      // 如果有其他音频在播放，先停止
      if (_currentlyPlayingIndex != null) {
        print('🔄 停止之前播放的音频，索引: $_currentlyPlayingIndex');
        await _audioPlayer?.stop();
        setState(() {
          _currentlyPlayingIndex = null;
        });
      }

      // 获取音频URL
      String? audioUrl = voiceItem['oss_url'];
      if (audioUrl == null || audioUrl.isEmpty) {
        print('❌ 音频URL为空: ${voiceItem['name']}');
        return;
      }

      print('🎵 开始播放音频: ${voiceItem['name']}, URL: $audioUrl');

      // 立即更新播放状态
      setState(() {
        _currentlyPlayingIndex = index;
      });

      // 设置音频源并播放
      await _audioPlayer?.setUrl(audioUrl);
      await _audioPlayer?.play();

      // 监听播放完成事件
      _audioPlayer?.playerStateStream.listen((state) {
        if (state.processingState == ProcessingState.completed) {
          print('✅ 音频播放完成: ${voiceItem['name']}');
          if (mounted) {
            setState(() {
              _currentlyPlayingIndex = null;
            });
          }
        }
      });
    } catch (e) {
      print('❌ 音频播放失败: $e');
      if (mounted) {
        setState(() {
          _currentlyPlayingIndex = null;
        });
      }
    }
  }

  /// 获取当前选中的音频信息
  Map? getSelectedVoice() {
    if (selectedStatus >= 0 && selectedStatus < VoiceList.length) {
      return VoiceList[selectedStatus];
    }
    return null;
  }

  /// 获取当前选中的音频索引
  int getSelectedIndex() {
    return selectedStatus;
  }

  /// 检查是否有音频被选中
  bool hasSelectedVoice() {
    return selectedStatus >= 0;
  }

  void stopVoice() async {
    await _audioPlayer?.stop();
    setState(() {
      _currentlyPlayingIndex = null;
    });
  }

  void selectVoice() async {
    stopVoice();
    BgmSelectDialog.show(context, selectedVoiceItem, onOk: (voiceMap) {
      int foundIndex =
          VoiceList.indexWhere((item) => item['id'] == voiceMap['id']);
      setState(() {
        selectedVoiceItem = voiceMap;
        if (foundIndex != -1) {
          selectedStatus = foundIndex;
        } else {
          selectedStatus = -1;
        }
      });
    });
  }

  /// 构建单个音频项
  Widget _buildItem(Map item, int index) {
    bool isSelected = selectedStatus == index;
    bool isPlaying = _currentlyPlayingIndex == index;

    return GestureDetector(
        onTap: () {
          print('🎵 点击音频项: ${item['name']}, 索引: $index');
          _playOrStopAudio(item, index);
        },
        child: Column(
          children: [
            Container(
                margin: EdgeInsets.only(right: 4.w),
                width: 66.w,
                height: 66.h,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14.r),
                  gradient: isSelected
                      ? LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: [
                            Color(0xFF4DA8FF),
                            Color(0xFF884AFF),
                          ],
                        )
                      : null,
                  border: isSelected
                      ? Border.all(
                          width: 2.w,
                          color: Colors.transparent,
                        )
                      : null,
                  color: isSelected ? Color(0xFFF0F9FF) : Colors.white,
                ),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12.r),
                    color: Colors.white,
                  ),
                  child: Center(
                    child: Container(
                      width: 56.w,
                      height: 56.h,
                      decoration: BoxDecoration(
                          color: index != 0
                              ? Color.fromRGBO(0, 0, 0, 0.3)
                              : Color(0xFFE5E6EB),
                          borderRadius: BorderRadius.circular(8.r)),
                      child: Stack(
                        children: [
                          if (index != 0 && item['cover_path'].isEmpty)
                            Center(
                              child: Image.network(
                                  'https://cdn-static.chanmama.com/sub-module/static-file/7/4/67fe156d1b',
                                  width: 28.w,
                                  height: 28.h),
                            ),
                          if (index != 0 && item['cover_path'].isNotEmpty)
                            Image.network(item['cover_path'],
                                width: 56.w, height: 56.h),
                          if (index != 0)
                            Positioned(
                                top: 0,
                                right: 0,
                                bottom: 0,
                                left: 0,
                                child: Container(
                                  decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(10.r),
                                      color: Color.fromRGBO(0, 0, 0, 0.4)),
                                )),
                          if (index != 0)
                            Center(
                                child: Image.network(
                                    isPlaying
                                        ? 'https://cdn-static.chanmama.com/sub-module/static-file/f/e/2f23a3d5a1'
                                        : 'https://cdn-static.chanmama.com/sub-module/static-file/4/8/1fc92c6ac9',
                                    width: 24.w,
                                    height: 24.h)),
                          if (index == 0)
                            Center(
                                child: Image.network(
                                    'https://cdn-static.chanmama.com/sub-module/static-file/2/f/c377dfea6a',
                                    width: 24.w,
                                    height: 24.h)),
                        ],
                      ),
                    ),
                  ),
                )),
            // 音频名称
            SizedBox(
              width: 66.w,
              child: Text(
                item['name'] ?? '未知音频',
                style: TextStyle(
                  fontSize: 12.sp,
                  color: isSelected ? Color(0xFF1C1C1E) : Color(0xFF636366),
                  fontWeight: isSelected ? FontWeight.w500 : FontWeight.normal,
                ),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                softWrap: false,
              ),
            ),
          ],
        ));
  }

  @override
  Widget build(BuildContext context) {
    return Container(
        width: double.infinity,
        child: Padding(
          padding: EdgeInsets.only(left: 12.w, right: 12.w),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('背景音乐',
                      style: TextStyle(
                          color: Color(0xFF1D2129),
                          fontWeight: FontWeight.w500,
                          fontSize: 16.sp)),
                  InkWell(
                    onTap: selectVoice,
                    child: Padding(
                      padding: EdgeInsets.only(
                          left: 12, top: 6, bottom: 6), // 增加点击区域
                      child: Row(
                        children: [
                          Text('更多',
                              style: TextStyle(
                                  color: Color(0xFF86909C),
                                  fontWeight: FontWeight.w400,
                                  fontSize: 12.sp)),
                          SizedBox(width: 2.w),
                          Icon(
                            Icons.arrow_forward_ios,
                            color: Color(0xFF86909C),
                            size: 10,
                          ),
                        ],
                      ),
                    ),
                  )
                ],
              ),
              SizedBox(height: 8.h),
              // 加载状态显示
              if (_isLoading)
                Container(
                  height: 60.h,
                  child: Center(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 16.w,
                          height: 16.w,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.w,
                            valueColor: AlwaysStoppedAnimation<Color>(
                                Color(0xFF12C2E9)),
                          ),
                        ),
                        SizedBox(width: 8.w),
                        Text(
                          '加载中...',
                          style: TextStyle(
                            fontSize: 14.sp,
                            color: Color(0xFF86909C),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else if (VoiceList.isEmpty)
                Container(
                  height: 60.h,
                  child: Center(
                    child: Text(
                      '暂无可用音乐',
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: Color(0xFF86909C),
                      ),
                    ),
                  ),
                )
              else
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal, // 横向滚动
                  child: Row(
                    children: [
                      ...List.generate(
                        VoiceList.length,
                        (index) => _buildItem(VoiceList[index], index),
                      ),
                    ],
                  ),
                ),
              SizedBox(height: 12.h),
            ],
          ),
        ));
  }
}
