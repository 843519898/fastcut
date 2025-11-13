import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter/services.dart';
import 'dart:io';
import 'package:flutter_module/services/video.dart';
import 'package:just_audio/just_audio.dart'; // 引入音频播放库

// VoiceSelectDialog 是一个底部弹窗组件，用于选择人声类型
class FontSelectDialog extends StatefulWidget {
  // item 用于接收外部传入的数据，类型为 Map，必须传递
  final Map item;
  static Function? onOk;  // 添加静态onOk回调

  // 构造函数，item 为必传参数
  const FontSelectDialog({Key? key, required this.item}) : super(key: key);

  // 静态方法，用于弹出底部弹窗，并将item传递给弹窗组件
  static Future<void> show(
      BuildContext context,
      Map item,
      {required Function(dynamic) onOk}
      ) async {
    print(item); // 打印传入的item，方便调试
    FontSelectDialog.onOk = onOk;
    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      constraints: BoxConstraints(maxHeight: 487.h),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
      ),
      // 通过命名参数将item传递给VoiceSelectDialog
      builder: (BuildContext context) => FontSelectDialog(item: item),
    );
  }

  @override
  State<FontSelectDialog> createState() => _VoiceSelectDialogState();
}

class _VoiceSelectDialogState extends State<FontSelectDialog> {
  List fontList = [];
  Map selectedItem = {};


  @override
  void initState() {
    super.initState();
    getFontList();
    setState(() {
      selectedItem = Map.from(widget.item); // 初始化为外部传入的item
    });
  }

  @override
  void dispose() {
    super.dispose();
  }

  void getFontList() async {
    try {
      final res = await getVideoResource({
        'type': 1
      });
      res as Map;
      setState(() {
        fontList = [
          {"type": "无", "status": '-2', "id": '-2', 'texture': 'https://cdn-static.chanmama.com/sub-module/static-file/2/f/c377dfea6a'},
          {"type": "系统", "status": '-1', "id": '-1', 'texture': ''},
          ...res['data'] ?? []
        ];
      });
    } catch (e) {
      // 捕获异常并打印，实际可做UI提示
      print('获取字体列表失败: ' + e.toString());
      setState(() {
        fontList = [];
      });
    }
  }

  void onResetList() {
    getFontList();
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
                  child: Text('字幕', style: TextStyle(color: Colors.white, fontSize: 16.sp, fontWeight: FontWeight.w500)),
                ),
                Positioned(
                    right: 4.w,
                    child: InkWell(
                      onTap: () {
                        FontSelectDialog.onOk?.call(selectedItem);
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
          Expanded(
            child: SingleChildScrollView(
              child: Container(
                padding: EdgeInsets.only(top: 12.h),
                child: fontList.isEmpty
                    ? Center(child: Text('暂无字体数据', style: TextStyle(color: Colors.white70, fontSize: 14.sp)))
                    : Wrap(
                  spacing: 12.w, // 水平间距
                  runSpacing: 12.h, // 垂直间距
                  children: List.generate(fontList.length, (index) {
                    final item = fontList[index];
                    return GestureDetector(
                        onTap: () {
                          setState(() {
                            selectedItem = item;
                          });
                        },
                        child: Container(
                          width: MediaQuery.of(context).size.width / 4 - 12.w,
                          height: 40.h,
                          decoration: BoxDecoration(
                              color: Color(0xFF38393B),
                              borderRadius: BorderRadius.circular(8.r),
                            border: Border.all(color: selectedItem['texture'] == item['texture'] ? Colors.white : Colors.transparent, width: 1.5.w)
                          ),
                          child: Center(
                            child: buildContent(item),
                          ),
                        )
                    );
                  }),
                ),
              ),
            ),
          )
        ],
      ),
    );
  }
}
