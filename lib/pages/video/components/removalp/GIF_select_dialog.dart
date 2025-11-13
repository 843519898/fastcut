import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter/services.dart';
import 'package:flutter_module/utils/tool/resolve_cdn.dart';

// VoiceSelectDialog 是一个底部弹窗组件，用于选择人声类型
class GifSelectDialog extends StatefulWidget {
  // item 用于接收外部传入的数据，类型为 Map，必须传递
  final Map item;
  static Function? onOk;  // 添加静态onOk回调

  // 构造函数，item 为必传参数
  const GifSelectDialog({Key? key, required this.item}) : super(key: key);

  // 静态方法，用于弹出底部弹窗，并将item传递给弹窗组件
  static Future<void> show(
      BuildContext context,
      Map item,
      {required Function(dynamic) onOk}
      ) async {
    print(item); // 打印传入的item，方便调试
    GifSelectDialog.onOk = onOk;
    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      constraints: BoxConstraints(maxHeight: 500.h),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
      ),
      // 通过命名参数将item传递给VoiceSelectDialog
      builder: (BuildContext context) => GifSelectDialog(item: item),
    );
  }

  @override
  State<GifSelectDialog> createState() => _GifSelectDialogState();
}

class _GifSelectDialogState extends State<GifSelectDialog> {
  List LUTList = [
    {
      'name': '无贴纸',
      'id': 0,
      'value': '',
    },
    {
      'name': '贴纸1',
      'id': 1,
      'value': 'gif_1.gif',
    },
    {
      'name': '贴纸2',
      'id': 2,
      'value': 'gif_2.gif',
    },
    {
      'name': '贴纸3',
      'id': 3,
      'value': 'gif_3.gif',
    },
    {
      'name': '贴纸4',
      'id': 4,
      'value': 'gif_4.gif',
    },
    {
      'name': '贴纸5',
      'id': 5,
      'value': 'gif_5.gif',
    },
    {
      'name': '贴纸6',
      'id': 6,
      'value': 'gif_6.gif',
    },
    {
      'name': '贴纸7',
      'id': 7,
      'value': 'gif_7.gif',
    },
    {
      'name': '贴纸8',
      'id': 8,
      'value': 'gif_8.gif',
    },
    {
      'name': '贴纸9',
      'id': 9,
      'value': 'gif_9.gif',
    },
    {
      'name': '贴纸10',
      'id': 10,
      'value': 'gif_10.gif',
    },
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
                  child: Text('贴纸', style: TextStyle(color: Colors.white, fontSize: 16.sp, fontWeight: FontWeight.w500)),
                ),
                Positioned(
                    right: 4.w,
                    child: InkWell(
                      onTap: () {
                        GifSelectDialog.onOk?.call(selectedItem);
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
                  spacing: 10.w, // 水平间距
                  runSpacing: 10.h, // 垂直间距
                  children: List.generate(LUTList.length, (index) {
                    final item = LUTList[index];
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
                                  'asset/GIF/${item['value']}', // 动态拼接gif路径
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
