import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter/services.dart';
import 'dart:io';
import 'package:flutter_module/services/video.dart';
import 'package:just_audio/just_audio.dart'; // 引入音频播放库
import 'package:flutter_module/utils/tool/resolve_cdn.dart';
import '../../../../models/subtitle.m.dart'; // 引入字幕模型
import 'package:fluttertoast/fluttertoast.dart';

// VoiceSelectDialog 是一个底部弹窗组件，用于选择人声类型
class SaySelectDialog extends StatefulWidget {
  // item 用于接收外部传入的数据，类型为 Map，必须传递
  final List item;
  final String audioVideo;
  final String voiceUrl;
  static Function? onOk;  // 添加静态onOk回调

  // 构造函数，item 为必传参数
  const SaySelectDialog({Key? key, required this.item, required this.audioVideo, required this.voiceUrl}) : super(key: key);

  // 静态方法，用于弹出底部弹窗，并将item传递给弹窗组件
  static Future<void> show(
      BuildContext context,
      List item,
      String audioVideo,
      String voiceUrl,
      {required Function(dynamic, dynamic) onOk}
      ) async {
    print('audioVideo------${audioVideo}'); // 打印传入的item，方便调试
    SaySelectDialog.onOk = onOk;
    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      constraints: BoxConstraints(maxHeight: 487.h),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
      ),
      // 通过命名参数将item传递给VoiceSelectDialog
      builder: (BuildContext context) => SaySelectDialog(item: item, audioVideo: audioVideo, voiceUrl: voiceUrl),
    );
  }

  @override
  State<SaySelectDialog> createState() => _VoiceSelectDialogState();
}

class _VoiceSelectDialogState extends State<SaySelectDialog> {
  List sayList = [];
  List selectedItem = [];
  List<Subtitle> subtitles = []; // 字幕数据
  Map<int, TextEditingController> textControllers = {}; // 文本编辑控制器
  Map<int, String> originalTexts = {}; // 原始文本备份
  static const int MAX_CHAR_COUNT = 250; // 最大字数限制
  int currentCharCount = 0; // 当前总字数
  bool isChecked = false;

  @override
  void initState() {
    super.initState();
    setState(() {
      sayList = widget.item;
      selectedItem = widget.item; // 初始化为外部传入的item
    });
    
    // 初始化字幕数据
    _initializeSubtitles();
  }

  @override
  void dispose() {
    // 清理文本控制器
    textControllers.values.forEach((controller) => controller.dispose());
    super.dispose();
  }

  /// 初始化字幕数据
  void _initializeSubtitles() {
    try {
      // 将传入的数据转换为字幕对象
      subtitles = sayList.map((item) {
        if (item is Subtitle) {
          return item;
        } else if (item is Map) {
          // 如果是Map格式，尝试转换为Subtitle对象
          return Subtitle(
            index: item['index'] ?? 0,
            start: item['start'] is Duration ? item['start'] : Duration.zero,
            end: item['end'] is Duration ? item['end'] : Duration.zero,
            text: item['text'] ?? '',
          );
        } else {
          // 默认创建一个空的字幕对象
          return Subtitle(
            index: 0,
            start: Duration.zero,
            end: Duration.zero,
            text: '',
          );
        }
      }).toList();

      // 为每个字幕创建文本控制器
      for (var subtitle in subtitles) {
        textControllers[subtitle.index] = TextEditingController(text: subtitle.text);
        originalTexts[subtitle.index] = subtitle.text;
      }

      // 计算初始总字数
      _calculateTotalCharCount();

      print('字幕数据初始化完成，共${subtitles.length}条字幕，总字数: $currentCharCount');
    } catch (e) {
      print('初始化字幕数据出错: $e');
    }
  }

  /// 格式化时间显示
  String _formatTime(Duration duration) {
    try {
      int hours = duration.inHours;
      int minutes = duration.inMinutes.remainder(60);
      int seconds = duration.inSeconds.remainder(60);
      int milliseconds = duration.inMilliseconds.remainder(1000);

      return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    } catch (e) {
      print('时间格式化出错: $e');
      return '00:00.00';
    }
  }

  /// 保存编辑的文案
  void _saveEditedText(int index, String newText) {
    try {
      // 检查是否超过字数限制
      if (_isOverCharLimit(newText, index)) {
        print('警告: 超过字数限制，当前尝试输入: ${newText.length}字，总字数将超过$MAX_CHAR_COUNT字');
        // 可以选择显示提示或阻止保存
        return;
      }

      setState(() {
        // 更新字幕对象的文本
        final subtitleIndex = subtitles.indexWhere((s) => s.index == index);
        if (subtitleIndex != -1) {
          subtitles[subtitleIndex] = Subtitle(
            index: subtitles[subtitleIndex].index,
            start: subtitles[subtitleIndex].start,
            end: subtitles[subtitleIndex].end,
            text: newText,
          );
        }
        
        // 更新selectedItem为Map格式
        selectedItem = subtitles.map((s) => <String, dynamic>{
          'index': s.index,
          'start': s.start,
          'end': s.end,
          'text': s.text,
        }).toList();

        // 重新计算总字数
        _calculateTotalCharCount();
      });
      
      print('文案已保存: 索引$index -> "$newText"，当前总字数: $currentCharCount/$MAX_CHAR_COUNT');
    } catch (e) {
      print('保存文案出错: $e');
    }
  }

  /// 计算总字数
  void _calculateTotalCharCount() {
    try {
      currentCharCount = 0;
      for (var subtitle in subtitles) {
        currentCharCount += subtitle.text.length;
      }
      print('当前总字数: $currentCharCount/$MAX_CHAR_COUNT');
    } catch (e) {
      print('计算总字数出错: $e');
    }
  }

  /// 检查是否超过字数限制
  bool _isOverCharLimit(String newText, int subtitleIndex) {
    try {
      // 计算如果更新这个字幕后的总字数
      int totalCount = 0;
      for (var subtitle in subtitles) {
        if (subtitle.index == subtitleIndex) {
          totalCount += newText.length;
        } else {
          totalCount += subtitle.text.length;
        }
      }
      return totalCount > MAX_CHAR_COUNT;
    } catch (e) {
      print('检查字数限制出错: $e');
      return false;
    }
  }

  void onChanged(item) {
    print(item);
    setState(() {
      isChecked = item;
    });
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

  Widget buildContent(item) {
    if (item['id'] == '-2') {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Image.network(item['texture'], width: 14.w, height: 14.h),
          SizedBox(width: 2.w),
          Text('无字幕', style: TextStyle(color: Color(0xFF888889), fontSize: 12.sp, fontWeight: FontWeight.w500))
        ],
      );
    }
    if (item['id'] == '-1') {
      return Text('系统', style: TextStyle(color: Colors.white, fontSize: 12.sp));
    }
    return Image.network(item['texture'], width: 31.w, height: 16.h);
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
                  child: Text('文案', style: TextStyle(color: Colors.white, fontSize: 16.sp, fontWeight: FontWeight.w500)),
                ),
                if (widget.audioVideo.isNotEmpty && widget.voiceUrl == widget.audioVideo)
                  Positioned(
                      left: 16.w,
                      top: 16.h,
                      child: InkWell(
                          child: Row(
                            children: [
                              Image.network(resolveCDN('@cdn?5a7f2a2b0425'), width: 16.w, height: 16.h),
                              SizedBox(width: 4.w),
                              Text('同步改口播', style: TextStyle(color: Color(0xFF999999), fontSize: 11.sp))
                            ],
                          )
                      )
                  ),
                if (widget.audioVideo.isEmpty || widget.voiceUrl != widget.audioVideo)
                  Positioned(
                      left: 12.w,
                      top: 8.h,
                      child: Row(
                        children: [
                          Checkbox(
                            value: isChecked,
                            onChanged: onChanged,
                            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap, // 缩小点击区域
                            visualDensity: VisualDensity.compact, // 紧凑显示
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(4.r), // 圆角4
                            ),
                            side: MaterialStateBorderSide.resolveWith((states) => const BorderSide(color: Colors.white, width: 1)), // 始终白色边框
                            checkColor: Colors.white, // 勾为白色
                            fillColor: MaterialStateProperty.resolveWith<Color>((states) {
                              if (states.contains(MaterialState.selected)) {
                                return const Color(0xFF4DA8FF); // 选中时底色
                              }
                              return Colors.transparent; // 未选中时透明
                            }),
                            // 通过Theme缩放Checkbox尺寸
                            splashRadius: 12,
                          ),
                          SizedBox(width: 4.w),
                          Text('同步改口播', style: TextStyle(color: Color(0xFF999999), fontSize: 11.sp))
                        ],
                      )
                  ),
                Positioned(
                    right: 4.w,
                    child: InkWell(
                      onTap: () {
                        // 检查总字数是否超过限制
                        if (currentCharCount > MAX_CHAR_COUNT) {
                          Fluttertoast.showToast(
                            msg: '总字数超过限制，请删除部分内容',
                            toastLength: Toast.LENGTH_SHORT,
                            gravity: ToastGravity.CENTER,
                            timeInSecForIosWeb: 1,
                            fontSize: 16.0,
                          );
                          return;
                        }
                        
                        // 保存所有编辑的文案
                        for (var entry in textControllers.entries) {
                          _saveEditedText(entry.key, entry.value.text);
                        }

                        print(subtitles);
                        SaySelectDialog.onOk?.call(subtitles, isChecked);
                        Navigator.of(context).pop();
                      },
                      child: Padding(
                        padding: EdgeInsets.all(12),
                        child: Icon(
                          Icons.check,
                          color: currentCharCount > MAX_CHAR_COUNT ? Colors.red : Color(0xFFC9CDD4),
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
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Padding(
                padding: EdgeInsets.only(left: 8.w),
                child: Text('使用同款视频音轨，不会更改口播文案', style: TextStyle(color: Color(0xFF999999), fontSize: 10.sp)),
              ),
              Padding(
                padding: EdgeInsets.only(right: 8.w),
                child: Text(
                  '$currentCharCount/$MAX_CHAR_COUNT', 
                  style: TextStyle(
                    color: currentCharCount > MAX_CHAR_COUNT ? Colors.red : Color(0xFFCCCCCC), 
                    fontSize: 12.sp
                  )
                ),
              )
            ],
          ),
          Expanded(
            child: SingleChildScrollView(
              child: Container(
                padding: EdgeInsets.only(top: 12.h),
                child: Column(
                  children: List.generate(subtitles.length, (index) {
                    final subtitle = subtitles[index];
                    return _buildSubtitleItem(subtitle, index);
                  }),
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: InkWell(
              onTap: () {
                try {
                  // 解析所有字幕文字并拼接
                  String allText = '';
                  for (var subtitle in subtitles) {
                    // 假设每个 subtitle 有 text 字段
                    allText += subtitle.text ?? '';
                  }
                  // 复制到剪贴板
                  Clipboard.setData(ClipboardData(text: allText));
                  // 弹出提示
                  Fluttertoast.showToast(
                    msg: '文案已复制',
                    toastLength: Toast.LENGTH_SHORT,
                    gravity: ToastGravity.CENTER,
                    timeInSecForIosWeb: 1,
                    fontSize: 16.0,
                  );
                  print('文案已复制到剪贴板: ' + allText);
                } catch (e) {
                  print('复制文案到剪贴板出错: ' + e.toString());
                  Fluttertoast.showToast(
                    msg: '复制失败',
                    toastLength: Toast.LENGTH_SHORT,
                    gravity: ToastGravity.CENTER,
                    timeInSecForIosWeb: 1,
                    fontSize: 16.0,
                  );
                }
              },
              child: Padding(
                padding: EdgeInsets.only(left: 20.w, right: 20.w, top: 8.h, bottom: 8.h),
                child: Container(
                  height: 48.h,
                  decoration: BoxDecoration(
                    color: Color(0xFF2F2F2F),
                    borderRadius: BorderRadius.circular(50)
                  ),
                  child: Center(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Image.network(resolveCDN('@cdn?3224a282ab75'), width: 24.w, height: 24.h),
                        SizedBox(width: 8.w),
                        Text('复制文案', style: TextStyle(color: Colors.white, fontSize: 16.sp))
                      ],
                    ),
                  ),
                ),
              ),
            )
          )
        ],
      ),
    );
  }

  /// 构建单个字幕项
  Widget _buildSubtitleItem(Subtitle subtitle, int index) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(color: Color(0xFF333333), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 时间信息行
          Row(
            children: [
              // 开始时间
              Container(
                padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4.r),
                ),
                child: Text(
                  _formatTime(subtitle.start),
                  style: TextStyle(
                    color: Color(0xFF86909C),
                    fontSize: 10.sp,
                  ),
                ),
              ),
              Expanded(
                child: Container(
                  child: TextField(
                    controller: textControllers[subtitle.index],
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14.sp,
                      height: 1.4,
                    ),
                    maxLines: null, // 支持多行
                    minLines: 1,
                    decoration: InputDecoration(
                      hintText: '请输入字幕文案...',
                      hintStyle: TextStyle(
                        color: Color(0xFF666666),
                        fontSize: 14.sp,
                      ),
                      contentPadding: EdgeInsets.all(12.w),
                      border: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      enabledBorder: InputBorder.none,
                    ),
                    onChanged: (value) {
                      // 检查字数限制
                      if (_isOverCharLimit(value, subtitle.index)) {
                        Fluttertoast.showToast(
                          msg: '总字数不能超过$MAX_CHAR_COUNT字',
                          toastLength: Toast.LENGTH_SHORT,
                          gravity: ToastGravity.CENTER,
                          timeInSecForIosWeb: 1,
                          fontSize: 16.0,
                        );
                      }
                      // 实时保存编辑内容
                      _saveEditedText(subtitle.index, value);
                    },
                    inputFormatters: [
                      // 添加输入格式化器，限制单个输入框的最大字符数
                      LengthLimitingTextInputFormatter(MAX_CHAR_COUNT),
                    ],
                  ),
                ),
              )
            ],
          ),
        ],
      ),
    );
  }
}
