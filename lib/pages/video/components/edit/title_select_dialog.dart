import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter/services.dart';
import 'dart:io';
import 'package:flutter_module/utils/tool/resolve_cdn.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:flutter_module/services/video.dart';
import 'package:flutter_module/components/full_screen_loading.dart'; // 新增：引入全屏加载组件

// VoiceSelectDialog 是一个底部弹窗组件，用于选择人声类型
class TitleSelectDialog extends StatefulWidget {
  // item 用于接收外部传入的数据，类型为 Map，必须传递
  final String title;
  static Function? onOk;  // 添加静态onOk回调

  // 构造函数，item 为必传参数
  const TitleSelectDialog({Key? key, required this.title}) : super(key: key);

  // 静态方法，用于弹出底部弹窗，并将item传递给弹窗组件
  static Future<void> show(
      BuildContext context,
      title,
      {required Function(dynamic) onOk}
      ) async {
    TitleSelectDialog.onOk = onOk;
    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      constraints: BoxConstraints(maxHeight: 487.h),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
      ),
      // 通过命名参数将item传递给VoiceSelectDialog
      builder: (BuildContext context) => TitleSelectDialog(title: title),
    );
  }

  @override
  State<TitleSelectDialog> createState() => _VoiceSelectDialogState();
}

class _VoiceSelectDialogState extends State<TitleSelectDialog> {
  String selectedItem = '';


  @override
  void initState() {
    super.initState();
    setState(() {
      selectedItem = widget.title; // 初始化为外部传入的item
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
                  child: Text('标题', style: TextStyle(color: Colors.white, fontSize: 16.sp, fontWeight: FontWeight.w500)),
                ),
                Positioned(
                    right: 4.w,
                    child: InkWell(
                      onTap: () {
                        TitleSelectDialog.onOk?.call(selectedItem);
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
          Expanded(
            child: Column(
              children: [
                Padding(
                  padding: EdgeInsets.only(left: 16.w, right: 16.w, top: 24.h, bottom: 24.h),
                  child: Container(
                    padding: EdgeInsets.only(left: 12.w, right: 12.w, bottom: 8.h),
                    decoration: BoxDecoration(
                      color: Color(0xFF2C2C2E),
                      borderRadius: BorderRadius.circular(8.r),
                      border: Border.all(width: 1.w, color: Color.fromRGBO(84, 84, 86, 0.6))
                    ),
                    child: Column(
                      children: [
                        // 新增：自动高度的文本输入框，初始值为widget.title，输入内容实时更新selectedItem
                        TextField(
                          controller: TextEditingController.fromValue(
                            TextEditingValue(
                              text: selectedItem,
                              selection: TextSelection.collapsed(offset: selectedItem.length),
                            ),
                          ),
                          minLines: 1,
                          maxLines: null, // 自动高度
                          style: TextStyle(color: Colors.white, fontSize: 14.sp),
                          decoration: InputDecoration(
                            hintText: '请输入标题',
                            hintStyle: TextStyle(color: Colors.white38),
                            border: InputBorder.none, // 去除底部横线
                            enabledBorder: InputBorder.none, // 去除底部横线
                            focusedBorder: InputBorder.none, // 去除底部横线
                          ),
                          maxLength: 100, // 最大字数限制
                          maxLengthEnforcement: MaxLengthEnforcement.enforced, // 强制限制
                          buildCounter: (
                            BuildContext context, {
                            required int currentLength,
                            required bool isFocused,
                            required int? maxLength,
                          }) {
                            return null; // 不显示默认计数器，由下方自定义显示
                          },
                          onChanged: (value) {
                            if (value.length > 100) return; // 超过100不处理
                            setState(() {
                              selectedItem = value;
                            });
                          },
                        ),
                        SizedBox(height: 24.h),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                InkWell(
                                  onTap: () async {
                                    FullScreenLoading.show(context, text: '');
                                    final res = await changeTitle({
                                      'title': selectedItem
                                    });
                                    res as Map;
                                    setState(() {
                                      selectedItem = res['data'];
                                    });
                                    FullScreenLoading.hide(context);
                                  },
                                  child: Container(
                                    width: 88.w,
                                    height: 24.h,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(40.r),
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
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Image.network(resolveCDN('@cdn?4cf5cd9a0394'), width: 16.w, height: 16.h),
                                          SizedBox(width: 4.w),
                                          Text('换一个', style: TextStyle(color: Colors.white, fontSize: 12.sp, fontWeight: FontWeight.w500))
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                SizedBox(width: 12.w),
                                InkWell(
                                  onTap: () {
                                    try {
                                      // 复制到剪贴板
                                      Clipboard.setData(ClipboardData(text: selectedItem));
                                      // 弹出提示
                                      Fluttertoast.showToast(
                                        msg: '文案已复制',
                                        toastLength: Toast.LENGTH_SHORT,
                                        gravity: ToastGravity.CENTER,
                                        timeInSecForIosWeb: 1,
                                        fontSize: 16.0,
                                      );
                                      print('文案已复制到剪贴板: ' + selectedItem);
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
                                  child: Container(
                                    width: 76.w,
                                    height: 24.h,
                                    decoration: BoxDecoration(
                                        color: Color(0xFF3B3D43),
                                        borderRadius: BorderRadius.circular(40.r)
                                    ),
                                    child: Center(
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Image.network(resolveCDN('@cdn?56d227e25cf2'), width: 16.w, height: 16.h),
                                          SizedBox(width: 4.w),
                                          Text('复制', style: TextStyle(color: Colors.white, fontSize: 12.sp, fontWeight: FontWeight.w500))
                                        ],
                                      ),
                                    ),
                                  ),
                                )
                              ],
                            ),
                            Text('${selectedItem.length}/100', style: TextStyle(color: Color(0xFF86909C), fontSize: 11.sp),)
                          ],
                        )
                      ],
                    ),
                  ),
                )
              ],
            )
          )
        ],
      ),
    );
  }
}
