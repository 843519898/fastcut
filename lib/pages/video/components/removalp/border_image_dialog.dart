import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter/services.dart';
import 'dart:io';
import 'package:flutter_module/services/video.dart';
import 'package:just_audio/just_audio.dart'; // 引入音频播放库

// VoiceSelectDialog 是一个底部弹窗组件，用于选择人声类型
class BorderImageDialog extends StatefulWidget {
  // item 用于接收外部传入的数据，类型为 Map，必须传递
  final Map item;
  static Function? onOk;  // 添加静态onOk回调

  // 构造函数，item 为必传参数
  const BorderImageDialog({Key? key, required this.item}) : super(key: key);

  // 静态方法，用于弹出底部弹窗，并将item传递给弹窗组件
  static Future<void> show(
      BuildContext context,
      Map item,
      {required Function(dynamic) onOk}
      ) async {
    BorderImageDialog.onOk = onOk;
    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      constraints: BoxConstraints(maxHeight: 487.h),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
      ),
      // 通过命名参数将item传递给VoiceSelectDialog
      builder: (BuildContext context) => BorderImageDialog(item: item),
    );
  }

  @override
  State<BorderImageDialog> createState() => _VoiceSelectDialogState();
}

class _VoiceSelectDialogState extends State<BorderImageDialog> {
  List borderImageList = [
    {
      'name': '无边框',
      'id': 0,
      'value': ''
    },
    {
      'name': '边框1',
      'id': 1,
      'value': 'border_1.png'
    },
    {
      'name': '边框2',
      'id': 2,
      'value': 'border_2.png'
    },
    {
      'name': '边框3',
      'id': 3,
      'value': 'border_3.png'
    },
    {
      'name': '边框4',
      'id': 4,
      'value': 'border_4.png'
    },
    {
      'name': '边框5',
      'id': 5,
      'value': 'border_5.png'
    },
    {
      'name': '边框6',
      'id': 6,
      'value': 'border_6.png'
    },
    {
      'name': '边框7',
      'id': 7,
      'value': 'border_7.png'
    },
    {
      'name': '边框8',
      'id': 8,
      'value': 'border_8.png'
    },
    {
      'name': '边框9',
      'id': 9,
      'value': 'border_9.png'
    },
    {
      'name': '边框10',
      'id': 10,
      'value': 'border_10.png'
    },
    {
      'name': '边框11',
      'id': 11,
      'value': 'border_11.png'
    }
  ];
  Map selectedItem = {};


  @override
  void initState() {
    super.initState();
    setState(() {
      selectedItem = widget.item;
    });
  }

  @override
  void dispose() {
    super.dispose();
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
                  child: Text('边框', style: TextStyle(color: Colors.white, fontSize: 16.sp, fontWeight: FontWeight.w500)),
                ),
                Positioned(
                    right: 4.w,
                    child: InkWell(
                      onTap: () {
                        BorderImageDialog.onOk?.call(selectedItem);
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
                child: Wrap(
                  spacing: 12.w, // 水平间距
                  runSpacing: 12.h, // 垂直间距
                  children: List.generate(borderImageList.length, (index) {
                    final item = borderImageList[index];
                    final bool isSelected = selectedItem['id'] == item['id']; // 判断当前项是否被选中
                    // 定义边框宽度
                    final double borderWidth = 2.0.h;
                    final double imageHeight = 104.h;
                    final double imageWidth = 60.w;
                    return GestureDetector(
                        onTap: () {
                          setState(() {
                            selectedItem = item;
                          });
                        },
                        child: Column(
                          children: [
                            // 选中时显示渐变边框，未选中时为普通背景
                            Container(
                              // 外层：渐变边框（尺寸比内容大，包裹内容）
                              height: imageHeight + borderWidth * 2,
                              width: imageWidth + borderWidth * 2,
                              decoration: isSelected
                                  ? BoxDecoration(
                                borderRadius: BorderRadius.circular(8.r + borderWidth),
                                gradient: LinearGradient(
                                  colors: [
                                    Color(0xFF3F96FF),
                                    Color(0xFF753FFF)
                                  ],
                                  begin: Alignment.centerLeft,
                                  end: Alignment.centerRight,
                                ),
                              )
                                  : BoxDecoration(
                                borderRadius: BorderRadius.circular(8.r + borderWidth),
                                color: Color(0xFF2C2C2E),
                              ),
                              alignment: Alignment.center, // 内容居中
                              child: index == 0 ? Container(
                                  height: imageHeight,
                                  width: imageWidth,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(8.r),
                                    color: Color(0xFF2C2C2E),
                                  ),
                                  child: Center(
                                    child: Image.asset(
                                      'asset/borderImage/ban.png',
                                      width: 24.w,
                                      height: 24.h,
                                    ),
                                  )
                              ) : Container(
                                // 内层：内容背景
                                height: imageHeight,
                                width: imageWidth,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(8.r),
                                  color: Color(0xFF2C2C2E),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(8.r),
                                  child: Image.asset(
                                    'asset/borderImage/${item['value']}',
                                    height: imageHeight,
                                    width: imageWidth,
                                    fit: BoxFit.cover, // 让图片填满容器
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(height: 4.h),
                            Text(item['name'], style: TextStyle(color: isSelected ? Colors.white : Color.fromRGBO(235, 235, 245, 0.6), fontSize: 12.sp,
                                fontWeight: isSelected ? FontWeight.w500 : FontWeight.w400))
                          ],
                        ),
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
