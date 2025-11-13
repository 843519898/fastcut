import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter/services.dart';
import 'dart:io';
import 'package:flutter_module/services/video.dart';
import 'package:just_audio/just_audio.dart'; // 引入音频播放库

// VoiceSelectDialog 是一个底部弹窗组件，用于选择人声类型
class BgmSelectDialog extends StatefulWidget {
  // item 用于接收外部传入的数据，类型为 Map，必须传递
  final Map item;
  static Function? onOk;  // 添加静态onOk回调

  // 构造函数，item 为必传参数
  const BgmSelectDialog({Key? key, required this.item}) : super(key: key);

  // 静态方法，用于弹出底部弹窗，并将item传递给弹窗组件
  static Future<void> show(
      BuildContext context,
      Map item,
      {required Function(dynamic) onOk}
      ) async {
    print(item); // 打印传入的item，方便调试
    BgmSelectDialog.onOk = onOk;
    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      constraints: BoxConstraints(maxHeight: 487.h),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
      ),
      // 通过命名参数将item传递给VoiceSelectDialog
      builder: (BuildContext context) => BgmSelectDialog(item: item),
    );
  }

  @override
  State<BgmSelectDialog> createState() => _BgmSelectDialogState();
}

class _BgmSelectDialogState extends State<BgmSelectDialog> {
  List typeList = [];
  int typeCurrent = 0;
  List VoiceList = [];

  AudioPlayer? _audioPlayer; // 音频播放器实例
  int? _currentlyPlayingIndex; // 当前正在播放的音频索引
  Map selectedVoiceItem = {}; // 当前选中的人声


  @override
  void initState() {
    super.initState();
    _initAudioPlayer(); // 初始化音频播放器
    getTypeApi();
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

      // 如果有其他音频在播放，先停止
      if (_currentlyPlayingIndex != null) {
        print('🔄 停止之前播放的音频，索引: $_currentlyPlayingIndex');
        await _audioPlayer?.stop();
      }

      // 获取音频URL
      String? audioUrl = voiceItem['oss_url'];
      if (audioUrl == null || audioUrl.isEmpty) {
        print('❌ 音频URL为空: ${voiceItem['name']}');
        setState(() {
          _currentlyPlayingIndex = null;
        });
        return;
      }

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
          print('✅ 弹窗音频播放完成: ${voiceItem['name']}');
        }
      });
    } catch (e) {
      print('❌ 弹窗音频播放失败: $e');
    }
  }

  void onResetList() async {
    getVoiceList();
  }

  void getTypeApi() async {
    final res = await getVideoCategory({
      'category_type': 2
    });
    res as Map;
    setState(() {
      typeList = res['data'];
    });
    getVoiceList();
  }

  void getVoiceList() async {
    try {
      final res = await getBgmList({
        'category_id': typeList[typeCurrent]['id'],
        'size': 100
      });
      res as Map;
      setState(() {
        VoiceList = [{
          'name': '无音乐',
          'id': -1,
        }, ...res['data']['list'] ?? []];
      });

    } catch (e) {
      print('❌ 获取人声列表失败: $e');
    }
  }

  /// 工具方法：将秒数转换为 01:01 这种 mm:ss 格式
  String formatDuration(dynamic seconds) {
    try {
      int sec = 0;
      if (seconds is int) {
        sec = seconds;
      } else if (seconds is String) {
        sec = int.tryParse(seconds) ?? 0;
      }
      int min = sec ~/ 60;
      int s = sec % 60;
      // 补零操作，保证始终是两位数
      String minStr = min.toString().padLeft(2, '0');
      String secStr = s.toString().padLeft(2, '0');
      return '$minStr:$secStr';
    } catch (e) {
      print('❌ 格式化duration失败: $e');
      return '00:00';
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
                  child: Text('音乐', style: TextStyle(color: Colors.white, fontSize: 16.sp, fontWeight: FontWeight.w500)),
                ),
                Positioned(
                    right: 4.w,
                    child: InkWell(
                      onTap: () {
                        BgmSelectDialog.onOk?.call(selectedVoiceItem);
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
                  Container(
                    padding: EdgeInsets.only(top: 12.h),
                    // 这里我们用SizedBox限制最大高度，然后用SingleChildScrollView让内容可以滚动
                    child: VoiceList.isEmpty
                        ? Center(child: Text('暂无音乐数据', style: TextStyle(color: Colors.white70, fontSize: 14.sp)))
                        : SizedBox(
                            height: 350.h, // 设置最大高度，超出部分可以滚动，300.h可以根据实际页面调整
                            child: SingleChildScrollView(
                              // SingleChildScrollView可以让内容在超出时上下滑动
                              child: Column(
                                children: List.generate(VoiceList.length, (index) {
                                  final item = VoiceList[index];
                                  return GestureDetector(
                                    onTap: () {
                                      // 点击播放或停止音频
                                      _playOrStopAudio(item, index);
                                    },
                                    child: Padding(
                                      padding: EdgeInsets.only(left: 12.w, right: 12.w),
                                      child: Container(
                                        width: double.infinity,
                                        child: Row(
                                          children: [
                                            Column(
                                              children: [
                                                // 背景色和图片
                                                Container(
                                                  width: 56.w,
                                                  height: 56.h,
                                                  decoration: BoxDecoration(
                                                    color: Color(0xFF38393B),
                                                    borderRadius: BorderRadius.circular(8),
                                                    border: selectedVoiceItem['id'] == VoiceList[index]['id'] ? Border.all(width: 1.5.w, color: Color(0xFF4DA8FF)) : null,
                                                  ),
                                                  child: Center(
                                                    child: Stack(
                                                      alignment: Alignment.center,
                                                      children: [
                                                        if (item['cover_path'].toString().isEmpty || index == 0)
                                                          Image.network('https://cdn-static.chanmama.com/sub-module/static-file/7/4/67fe156d1b', width: 24.w, height: 24.h),
                                                        if (item['cover_path'].toString().isNotEmpty && index != 0)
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
                                              ],
                                            ),
                                            SizedBox(width: 12.w),
                                            Expanded(
                                              child: Container(
                                                height: 73.h,
                                                decoration: BoxDecoration(
                                                  border: Border(
                                                    bottom: BorderSide(
                                                      color: Color.fromRGBO(255, 255, 255, 0.1),
                                                      width: 1,
                                                    ),
                                                  ),
                                                ),
                                                child: Row(
                                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                  children: [
                                                    Column(
                                                      crossAxisAlignment: CrossAxisAlignment.start,
                                                      mainAxisAlignment: MainAxisAlignment.center,
                                                      children: [
                                                        SizedBox(
                                                          child: Text(
                                                            item['name'] ?? '未知音频',
                                                            style: TextStyle(
                                                              fontSize: 14.sp,
                                                              fontWeight: FontWeight.w500,
                                                              color: Colors.white,
                                                            ),
                                                            textAlign: TextAlign.center,
                                                            maxLines: 1,
                                                            overflow: TextOverflow.ellipsis,
                                                            softWrap: false,
                                                          ),
                                                        ),
                                                        if (item['id'] != -1)
                                                          SizedBox(height: 4.h),
                                                        if (item['id'] != -1)
                                                          Text(formatDuration(item['duration']), style: TextStyle(color: Color(0xFF8C8C8C), fontSize: 12.sp)),
                                                      ],
                                                    ),
                                                    if (selectedVoiceItem['id'] == VoiceList[index]['id'])
                                                      Image.network('https://cdn-static.chanmama.com/sub-module/static-file/0/a/3c109faea3', width: 18.w, height: 18.h)
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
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
