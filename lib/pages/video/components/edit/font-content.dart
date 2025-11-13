import 'package:flutter/material.dart';
import 'package:flutter_module/routes/routes_change.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../../utils/tool/resolve_cdn.dart';
import 'package:flutter_module/services/video.dart';

class FontContent extends StatefulWidget {
  final dynamic params;

  const FontContent({super.key, this.params});

  @override
  State<FontContent> createState() => FontContentState();
}

class FontContentState extends State<FontContent> {
  List fontList = []; // 存储接口返回的字体列表
  int selectedStatus = 2; // 当前选中的状态，-2为“无”，-1为“系统”，其余为字体id

  @override
  void initState() {
    super.initState();
    getFontList();
  }

  @override
  void dispose() {
    super.dispose();
  }

  getSelectItem() {
    return fontList[selectedStatus];
  }

  void getFontList() async {
    try {
      final res =
          widget.params != null && widget.params['digital_model_id'] != null
              ? await getAllDigitalFonts()
              : await getVideoResource({'type': 1});
      res as Map;
      setState(() {
        fontList = [
          {
            "type": "无",
            "status": '-2',
            'texture':
            'https://cdn-static.chanmama.com/sub-module/static-file/2/f/c377dfea6a'
          },
          {"type": "系统", "status": '-1', 'texture': ''},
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

  // 构建单个字体项
  Widget _buildItem(Map item, int index) {
    bool isSelected = selectedStatus == index;
    return GestureDetector(
        onTap: () {
          setState(() {
            selectedStatus = index;
          });
          // 这里可以加回调，通知父组件选中的字体
          print('选中字体: ' + item.toString());
        },
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
                margin: EdgeInsets.only(right: 4.w),
                width: 90.w,
                height: 46.h,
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
                  ) : null,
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
                      width: 80.w,
                      height: 36.h,
                      decoration: BoxDecoration(
                        color: Color(0xFFF2F3F5), // 选中高亮
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Center(
                        child: _buildFontContent(item, index),
                      ),
                    ),
                  ),
                )
            ),
          ],
        ));
  }

  // 根据类型渲染内容
  Widget _buildFontContent(Map item, index) {
    if (index == 1) {
      return Text('系统',
          style: TextStyle(fontSize: 14.sp, color: Color(0xFF1D2129)));
    } else {
      // 其他字体，显示图片
      String? texture = item['texture'] ?? item['preview'];
      if (texture != null && texture.isNotEmpty) {
        return Image.network(
          texture,
          width: 32.w,
          height: 16.h,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) {
            return Text('加载失败',
                style: TextStyle(fontSize: 12.sp, color: Colors.red));
          },
        );
      } else {
        return Text('无图片',
            style: TextStyle(fontSize: 12.sp, color: Colors.grey));
      }
    }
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
              Text('字体样式',
                  style: TextStyle(
                      color: Color(0xFF1D2129),
                      fontWeight: FontWeight.w500,
                      fontSize: 16.sp)),
              SizedBox(height: 8.h),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal, // 横向滚动
                child: Row(
                  children: [
                    ...List.generate(
                      fontList.length,
                      (index) => _buildItem(fontList[index], index),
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
