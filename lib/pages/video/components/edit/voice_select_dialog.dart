import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter/services.dart';
import 'dart:io';
import 'package:flutter_module/services/video.dart';
import 'package:just_audio/just_audio.dart'; // 引入音频播放库
import 'package:flutter_module/components/full_screen_loading.dart'; // 新增：引入全屏加载组件
import 'package:flutter_module/pages/video/components/video_handle.dart';

// VoiceSelectDialog 是一个底部弹窗组件，用于选择人声类型
class VoiceSelectDialog extends StatefulWidget {
  // item 用于接收外部传入的数据，类型为 Map，必须传递
  final Map item;
  final List subtitles;
  final String audioVideo;
  static Function? onOk;  // 添加静态onOk回调

  // 构造函数，item 为必传参数
  const VoiceSelectDialog({Key? key, required this.item, required this.subtitles, required this.audioVideo}) : super(key: key);

  // 静态方法，用于弹出底部弹窗，并将item传递给弹窗组件
  static Future<void> show(
      BuildContext context, 
      Map item,
      List subtitles,
      String audioVideo,
      {required Function(dynamic) onOk}
    ) async {
    print(item); // 打印传入的item，方便调试
    VoiceSelectDialog.onOk = onOk;
    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      constraints: BoxConstraints(maxHeight: 487.h),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
      ),
      // 通过命名参数将item传递给VoiceSelectDialog
      builder: (BuildContext context) => VoiceSelectDialog(item: item, subtitles: subtitles, audioVideo: audioVideo),
    );
  }

  @override
  State<VoiceSelectDialog> createState() => _VoiceSelectDialogState();
}

class _VoiceSelectDialogState extends State<VoiceSelectDialog> {
  List typeList = [];
  int typeCurrent = 0;
  List VoiceList = [];
  List subtitles = [];

  AudioPlayer? _audioPlayer; // 音频播放器实例
  int? _currentlyPlayingIndex; // 当前正在播放的音频索引
  Map selectedVoiceItem = {}; // 当前选中的人声


  @override
  void initState() {
    super.initState();
    _initAudioPlayer(); // 初始化音频播放器
    getTypeApi();
    subtitles = widget.subtitles;
    selectedVoiceItem = Map.from(widget.item); // 初始化为外部传入的item
  }

  @override
  void dispose() {
    _audioPlayer?.dispose(); // 释放音频播放器资源
    super.dispose();
  }

  /// 初始化音频播放器
  void _initAudioPlayer() {
    try {
      _audioPlayer = AudioPlayer();
      print('✅ 弹窗音频播放器初始化成功');
    } catch (e) {
      print('❌ 弹窗音频播放器初始化失败: $e');
    }
  }

  /// 播放或停止音频
  Future<void> _playOrStopAudio(Map voiceItem, int index) async {
    try {
      setState(() {
        selectedVoiceItem = voiceItem;
      });
      print('🎵 弹窗处理音频播放: ${voiceItem['name']}, 索引: $index');
      // 如果点击的是当前正在播放的音频，停止播放
      if (_currentlyPlayingIndex == index) {
        print('🔄 停止当前播放的音频: ${voiceItem['name']}');
        await _audioPlayer?.stop();
        return;
      }

      // 如果有其他音频在播放，先停止
      if (_currentlyPlayingIndex != null) {
        print('🔄 停止之前播放的音频，索引: $_currentlyPlayingIndex');
        await _audioPlayer?.stop();
      }

      // 获取音频URL
      String? audioUrl = voiceItem['audition_path'];
      if (audioUrl == null || audioUrl.isEmpty) {
        print('❌ 音频URL为空: ${voiceItem['name']}');
        return;
      }
      // 设置音频源并播放
      await _audioPlayer?.setUrl(audioUrl);
      await _audioPlayer?.play();

      // 监听播放完成事件
      _audioPlayer?.playerStateStream.listen((state) {
        if (state.processingState == ProcessingState.completed) {
          print('✅ 弹窗音频播放完成: ${voiceItem['name']}');
        }
      });
    } catch (e) {
      print('❌ 弹窗音频播放失败: $e');
    }
  }

  void onResetList() {
    getVoiceList();
  }

  // 获取人声类型列表
  void getTypeApi() async {
    final res = await getVideoCategory({
      'category_type': 1
    });
    res as Map;
    setState(() {
      typeList = res['data'];
    });
    getVoiceList();
  }

  // 获取人声资源列表
  void getVoiceList() async {
    try {
      final res = await getVoiceResource({
        'category_id': typeList[typeCurrent]['id'],
        'size': 100
      });
      res as Map;
      setState(() {
        if (widget.audioVideo != '') {
          VoiceList = [
            {
              'id': -1,
              'audition_path': '',
              'name': '无人声'
            },
            ...res['data']['list'] ?? []
          ];
        } else {
          VoiceList = res['data']['list'] ?? [];
        }
      });

    } catch (e) {
      print('❌ 获取人声列表失败: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.only(
        topLeft: Radius.circular(16.r),
        topRight: Radius.circular(16.r),
      ),
      child: contextWidget(),
    );
  }

  // 构建人声类型标签
  Widget _buildItem(item, index) {
    return InkWell(
      onTap: () {
        setState(() {
          typeCurrent = index;
        });
        onResetList();
      },
      child: Padding(
        padding: EdgeInsets.only(right: 24.w),
        child: Text(item['name'], style: TextStyle(color: typeCurrent == index ? Colors.white : Color(0xFF86909C),fontWeight: typeCurrent == index ? FontWeight.w500 : FontWeight.w400,  fontSize: 14.sp)),
      ),
    );
  }

  // 构建弹窗内容
  Widget contextWidget() {

    return Container(
      decoration: BoxDecoration(
        color: Color(0xFF262626)
      ),
      child: Column(
        children: [
          Container(
            height: 48.h,
            child: Stack(
              children: [
                Center(
                  child: Text('人声', style: TextStyle(color: Colors.white, fontSize: 16.sp, fontWeight: FontWeight.w500)),
                ),
                Positioned(
                  right: 4.w,
                  child: InkWell(
                    onTap: () async {
                      VoiceSelectDialog.onOk?.call(selectedVoiceItem);
                      Navigator.of(context).pop();
                    },
                    child: Padding(
                      padding: EdgeInsets.all(12),
                      child: Icon(
                        Icons.check,
                        color: Color(0xFFC9CDD4),
                        size: 24,
                      ),
                    ),
                  )
                )
              ],
            ),
          ),
          Container(
            height: 0.5.h,
            color: Color.fromRGBO(255, 255, 255, 0.1),
          ),
          SizedBox(height: 12.h),
          Padding(
              padding: EdgeInsets.all(12.w),
              child: Column(
                children: [
                  Row(
                    children: [
                      ...List.generate(
                        typeList.length, (index) => _buildItem(typeList[index], index),
                      ),
                    ],
                  ),
                  SizedBox(
                    height: 350.h,
                    child: SingleChildScrollView(
                      child: Container(
                        padding: EdgeInsets.only(top: 12.h),
                        alignment: Alignment.topLeft,
                        child: VoiceList.isEmpty
                            ? Center(child: Text('暂无人声数据', style: TextStyle(color: Colors.white70, fontSize: 14.sp)))
                            : Wrap(
                          alignment: WrapAlignment.start,
                          spacing: 8.w, // 水平间距
                          runSpacing: 15.h, // 垂直间距
                          children: List.generate(VoiceList.length, (index) {
                            final item = VoiceList[index];
                            return GestureDetector(
                              onTap: () {
                                // 点击播放或停止音频
                                _playOrStopAudio(item, index);
                              },
                              child: Container(
                                width: (MediaQuery.of(context).size.width - 24.w - 8.w * 4) / 5, // 计算每个item宽度，保证一行5个
                                // 24.w为左右padding，8.w*4为4个间距
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    Column(
                                      children: [
                                        // 背景色和图片
                                        Container(
                                          width: 56.w,
                                          height: 56.h,
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(8),
                                            border: selectedVoiceItem['id'] == VoiceList[index]['id'] ? Border.all(width: 1.5.w, color: Color(0xFF4DA8FF)) : null,                                          ),
                                          child: Center(
                                            child: Stack(
                                              alignment: Alignment.center,
                                              children: [
                                                if ((item['cover_path'] ?? '').isEmpty)
                                                Image.network('https://cdn-static.chanmama.com/sub-module/static-file/e/4/55f894fe79', width: 28.w, height: 28.h),
                                                if ((item['cover_path'] ?? '').isNotEmpty)
                                                  Image.network(item['cover_path'], width: 56.w, height: 56.h),
                                                if (selectedVoiceItem['id'] == VoiceList[index]['id'])
                                                  Container(
                                                    width: 56.w,
                                                    height: 56.h,
                                                    decoration: BoxDecoration(
                                                        color: Color.fromRGBO(0, 0, 0, 0.75),
                                                        borderRadius: BorderRadius.circular(8)
                                                    ),
                                                    child: Center(
                                                      child: Image.network('https://cdn-static.chanmama.com/sub-module/static-file/d/e/c2f0368362', width: 26.w, height: 17.h),
                                                    ),
                                                  )
                                              ],
                                            ),
                                          ),
                                        ),
                                        SizedBox(height: 4.h),
                                        SizedBox(
                                          width: 66.w,
                                          child: Text(
                                            item['name'] ?? '未知音频',
                                            style: TextStyle(
                                              fontSize: 12.sp,
                                              color: selectedVoiceItem['id'] == VoiceList[index]['id'] ? Colors.white : Color(0xFF86909C),
                                            ),
                                            textAlign: TextAlign.center,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            softWrap: false,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }),
                        ),
                      ),
                    ),
                  ),
                ],
              )
          ),
        ],
      ),
    );
  }
}
