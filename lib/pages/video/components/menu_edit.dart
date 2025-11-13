import 'package:flutter/material.dart';
import 'package:flutter_module/utils/tool/resolve_cdn.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_module/pages/video/components/edit/material_select_dialog.dart';
import 'package:flutter_module/pages/video/components/edit/font_select_dialog.dart';
import 'package:flutter_module/pages/video/components/edit/voice_select_dialog.dart';
import 'package:flutter_module/pages/video/components/edit/bgm_select_dialog.dart';
import 'package:flutter_module/pages/video/components/video_handle.dart';
import 'package:flutter_module/components/full_screen_loading.dart'; // 新增：引入全屏加载组件
import 'package:flutter_module/services/video.dart';
import 'package:flutter_module/pages/video/components/edit/say_select_dialog.dart';
import 'package:flutter_module/pages/video/components/edit/title_select_dialog.dart';
import 'package:flutter_module/pages/video/components/removalp/removalp_edit_dialog.dart';
import 'package:flutter_module/utils/track_event.dart';

class MenuEdit extends StatefulWidget {
  final String audioVideo;
  final Map font_default;
  final List subtitles;
  final Map videoMergeParams; // 视频参数
  // 新增：回调参数，类型为Function(String)
  final Function(String, dynamic)? onVideoChanged;
  // 新增：回调参数，类型为Function(Map)?
  final Function(Map)? onFontChanged;
  final Function(Map)? onParamsChanged;
  final Function(dynamic)? onSubtitlesChanged;
  final Function(dynamic)? onChangeLUT;

  const MenuEdit({
    super.key,
    required this.audioVideo,
    required this.font_default,
    required this.subtitles,
    required this.videoMergeParams,
    this.onVideoChanged,
    this.onFontChanged,
    this.onParamsChanged,
    this.onSubtitlesChanged,
    this.onChangeLUT
  });

  @override
  State<MenuEdit> createState() => _MenuEditState();
}

class _MenuEditState extends State<MenuEdit> {
  Map newTtsLink = {};
  Map bgmSelect = {
    'id': -1,
    'name': '无音乐',
  };

  @override
  void initState() {
    super.initState();
    setState(() {
      if (widget.videoMergeParams['voiceContent'].containsKey('id')) {
        newTtsLink = widget.videoMergeParams['voiceContent'];
      } else if (widget.audioVideo != ''){
        newTtsLink = {
          'id': -1,
          'audition_path': widget.audioVideo,
          'name': '原视频音轨'
        };
      }
      if (widget.videoMergeParams['bgmContent'].containsKey('id')) {
        bgmSelect = widget.videoMergeParams['bgmContent'];
      }
    });
  }

  Future<String> getTTs(allText, voice_id) async {
    final res = await createTTs({
      'text': allText,
      'voice_id': voice_id
    });
    res as Map;
    final s = await lunXunApi(res['data']['task_id']);
    return s;
  }

  Future<String> lunXunApi(task_id) async {
    final res = await getTaskTTs({
      'task_id': task_id
    });
    res as Map;
    if (res['data'].isNotEmpty) {
      return res['data'][0];
    } else {
      await lunXunApi(task_id);
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      right: 0,
      width: 68.w,
      bottom: 38.h,
      child: Column(
        children: [
          InkWell(
            onTap: () {
              MaterialSelectDialog.show(context, widget.videoMergeParams['material'], widget.videoMergeParams['product'], widget.videoMergeParams['voiceUrl'], 0, 0, false, '重新生成', onOk: (selectedItems, audioVideoDuration) async {
                try {
                  FullScreenLoading.show(context, text: '正在处理素材...');

                  print('widget.videoMergeParams---${widget.videoMergeParams['voiceUrl']}');
                  String finalVideoUrl = '';

                  finalVideoUrl = await VideoHandle.mergeVideo(selectedItems, widget.videoMergeParams['voiceUrl'], audioVideoDuration, false);

                  if (widget.videoMergeParams['bgmUrl'] != '') {
                    finalVideoUrl = await VideoHandle.replaceVideoAudioWithAudioList(finalVideoUrl, [widget.videoMergeParams['bgmUrl']]);
                  }
                  // 新增：调用回调，把新路径传递给外层
                  if (widget.onVideoChanged != null) {
                    try {
                      widget.onVideoChanged!(finalVideoUrl, selectedItems);
                    } catch (e) {
                      print(e);
                    }
                  }
                  print('finalVideoUrl-----${finalVideoUrl}');
                  FullScreenLoading.hide(context);
                } catch (e) {
                  FullScreenLoading.hide(context);
                }
              }, onClose: () {});
            },
            child: Column(
              children: [
                Image.asset('asset/images/video/1.png', width: 24.w, height: 24.h),
                SizedBox(height: 2.h),
                Text('素材', style: TextStyle(color: Colors.white, fontSize: 11.sp, fontWeight: FontWeight.w500))
              ],
            ),
          ),
          SizedBox(height: 18.h),
          InkWell(
            onTap: () {
              SaySelectDialog.show(context, widget.videoMergeParams['subtitles'], widget.audioVideo, widget.videoMergeParams['voiceUrl'], onOk: (subtitles, isChecked) async {
                try {
                  print('MenuEdit: 收到字幕更新回调，字幕数量: ${subtitles.length}');
                  FullScreenLoading.show(context, text: '正在处理文案...');

                  if (isChecked) {
                    // isChecked是true，需要同步更改口播
                    // 解析所有字幕文字并拼接
                    String allText = '';
                    for (var subtitle in subtitles) {
                      // 假设每个 subtitle 有 text 字段
                      allText += subtitle.text ?? '';
                    }
                    final str = await getTTs(allText, newTtsLink['id']);
                    print(str);
                    print('所有字幕拼接后的文字: $allText');

                    final audioUrl = await VideoHandle.downOneAudioFile(str, '');
                    await widget.onParamsChanged!({ 'key': 'voiceUrl', 'value': audioUrl });
                    List<String> arr = [];
                    if (widget.videoMergeParams['bgmUrl'] != ''){
                      arr = [audioUrl, widget.videoMergeParams['bgmUrl']];
                    } else {
                      arr = [audioUrl];
                    }
                    final finalVideoUrl = await VideoHandle.replaceVideoAudioWithAudioList(widget.videoMergeParams['videoUrl'], arr);
                    widget.onVideoChanged!(finalVideoUrl, widget.videoMergeParams['material']);
                  }

                  if (widget.onSubtitlesChanged != null) {
                    widget.onSubtitlesChanged!(subtitles);
                  }

                  FullScreenLoading.hide(context);
                } catch (e, s) {
                  print('MenuEdit: onSubtitlesChanged回调出错:');
                  print(e);
                  print(s);
                }
              });
            },
            child: Column(
              children: [
                Image.asset('asset/images/video/4.png', width: 24.w, height: 24.h),
                SizedBox(height: 2.h),
                Text('文案', style: TextStyle(color: Colors.white, fontSize: 11.sp, fontWeight: FontWeight.w500))
              ],
            ),
          ),
          SizedBox(height: 18.h),
          InkWell(
            onTap: () {
              FontSelectDialog.show(context, widget.font_default, onOk: (item) {
                print(widget.font_default);
                print(item);
                if (widget.onFontChanged != null) {
                  try {
                    widget.onFontChanged!(item as Map);
                  } catch (e) {
                    print(e);
                  }
                }
              });
            },
            child: Column(
              children: [
                Image.asset('asset/images/video/5.png', width: 24.w, height: 24.h),
                SizedBox(height: 2.h),
                Text('字幕', style: TextStyle(color: Colors.white, fontSize: 11.sp, fontWeight: FontWeight.w500))
              ],
            ),
          ),
          SizedBox(height: 18.h),
          InkWell(
            onTap: () {
              VoiceSelectDialog.show(context, newTtsLink, widget.subtitles, widget.audioVideo, onOk: (selectedItems) async {
                FullScreenLoading.show(context, text: '正在处理人声...');
                setState(() {
                  newTtsLink = selectedItems;
                });
                if (selectedItems['id'] == -1) {
                  List<String> arr = [];

                  if (widget.audioVideo != '') {
                    // audioVideo有值说明是在一键快剪流程有原视频音轨路径
                    // 选择了无人声，走原视频音轨 // 并且还要携带bgm
                    if (widget.videoMergeParams['bgmUrl'] != ''){
                      arr = [widget.audioVideo, widget.videoMergeParams['bgmUrl']];
                    } else {
                      arr = [widget.audioVideo];
                    }
                  } else {
                    // audioVideo没值说明没有原视频音轨走正常更换逻辑 (正常逻辑人声是必选的不会有-1)
                  }

                  await widget.onParamsChanged!({ 'key': 'voiceUrl', 'value': widget.audioVideo });


                  final finalVideoUrl = await VideoHandle.replaceVideoAudioWithAudioList(widget.videoMergeParams['videoUrl'], arr);

                  widget.onVideoChanged!(finalVideoUrl, widget.videoMergeParams['material']);
                  FullScreenLoading.hide(context);
                } else {
                  // 解析所有字幕文字并拼接
                  String allText = '';
                  for (var subtitle in widget.videoMergeParams['subtitles']) {
                    // 假设每个 subtitle 有 text 字段
                    allText += subtitle.text ?? '';
                  }
                  final str = await getTTs(allText, selectedItems['id']);
                  print(str);
                  print('所有字幕拼接后的文字: $allText');

                  // final VideoUrl = await VideoHandle.mergeDirectVideo(widget.material);
                  final audioUrl = await VideoHandle.downOneAudioFile(str, '');
                  await widget.onParamsChanged!({ 'key': 'voiceUrl', 'value': audioUrl });
                  List<String> arr = [];
                  if (widget.videoMergeParams['bgmUrl'] != ''){
                    arr = [audioUrl, widget.videoMergeParams['bgmUrl']];
                  } else {
                    arr = [audioUrl];
                  }
                  final finalVideoUrl = await VideoHandle.replaceVideoAudioWithAudioList(widget.videoMergeParams['videoUrl'], arr);
                  widget.onVideoChanged!(finalVideoUrl, widget.videoMergeParams['material']);
                  FullScreenLoading.hide(context);
                }
              });
            },
            child: Column(
              children: [
                Image.asset('asset/images/video/3.png', width: 24.w, height: 24.h),
                SizedBox(height: 2.h),
                Text('人声', style: TextStyle(color: Colors.white, fontSize: 11.sp, fontWeight: FontWeight.w500))
              ],
            ),
          ),
          SizedBox(height: 18.h),
          InkWell(
            onTap: () async {
              BgmSelectDialog.show(context, bgmSelect, onOk: (selectedBgmItem) async {
                FullScreenLoading.show(context, text: '正在处理背景音乐...');
                print(selectedBgmItem);
                setState(() {
                  bgmSelect = selectedBgmItem;
                });
                List<String> arr = [];
                if (selectedBgmItem['id'] == -1) {
                  arr = [widget.videoMergeParams['voiceUrl']];
                  await widget.onParamsChanged!({ 'key': 'bgmUrl', 'value': '' });
                } else {
                  final bgmUrl = await VideoHandle.downOneAudioFile(selectedBgmItem['oss_url'], 'ossBgm_${selectedBgmItem['id']}.wav');
                  arr = [widget.videoMergeParams['voiceUrl'], bgmUrl];
                  await widget.onParamsChanged!({ 'key': 'bgmUrl', 'value': bgmUrl });
                }
                final finalVideoUrl = await VideoHandle.replaceVideoAudioWithAudioList(widget.videoMergeParams['videoUrl'], arr);
                widget.onVideoChanged!(finalVideoUrl, widget.videoMergeParams['material']);
                FullScreenLoading.hide(context);
              });
            },
            child: Column(
              children: [
                Image.asset('asset/images/video/2.png', width: 24.w, height: 24.h),
                SizedBox(height: 2.h),
                Text('音乐', style: TextStyle(color: Colors.white, fontSize: 11.sp, fontWeight: FontWeight.w500))
              ],
            ),
          ),
          SizedBox(height: 18.h),
          InkWell(
            onTap: () {
              TitleSelectDialog.show(context, widget.videoMergeParams['title'], onOk: (item) {});
            },
            child: Column(
              children: [
                Image.asset('asset/images/video/6.png', width: 24.w, height: 24.h),
                SizedBox(height: 2.h),
                Text('标题', style: TextStyle(color: Colors.white, fontSize: 11.sp, fontWeight: FontWeight.w500))
              ],
            ),
          ),
          SizedBox(height: 18.h),
          InkWell(
            onTap: () {
              TrackEvent.report('VideoPreview', 'Click', 'Deduplication', '', '{}');

              RemovalpEditDialog.show(context, widget.videoMergeParams['selectedRemovalp'], widget.videoMergeParams['videoDuration'], onOk: (selectedItem, time) async {
                await widget.onParamsChanged!({ 'key': 'selectedRemovalp', 'value': selectedItem });
                await widget.onChangeLUT!(time);
                print(time);
              });
            },
            child: Stack(
              children: [
                Container(
                  width: 52.w,
                  height: 52.h,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(52.r),
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        Color(0xFF4DA8FF),
                        Color(0xFF884AFF),
                      ],
                    ),
                  ),
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Image.asset('asset/images/video/7.png', width: 20.w, height: 20.h),
                        Text('去重', style: TextStyle(color: Colors.white, fontSize: 11.sp, fontWeight: FontWeight.w500),)
                      ],
                    ),
                  ),
                ),
                Positioned(
                    right: 0,
                    top: 0,
                    child: Container(
                      width: 18.w,
                      height: 18.h,
                      decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18.r),
                          color: Colors.red
                      ),
                      child: Center(
                        child: Text(widget.videoMergeParams['selectedRemovalp'].length.toString(), style: TextStyle(color: Colors.white, fontSize: 12.sp)),
                      ),
                    )
                )
              ],
            ),
          )
        ],
      )
    );
  }
}