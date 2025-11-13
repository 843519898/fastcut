import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class UpdateInstr extends StatelessWidget {
  const UpdateInstr({@required this.data});
  final List<String>? data;

  @override
  Widget build(BuildContext context) {
    int len = data?.length ?? 0;
    return Container(
      padding: EdgeInsets.only(
          left: 30, right: 20, top: 15.w, bottom: 15.w), // 调整内边距
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          for (var i = 0; i < len; i++)
            Container(
              width: double.infinity, // 确保容器占满宽度
              margin: const EdgeInsets.only(bottom: 8), // 减小间距
              child: Text(
                '${i + 1}、${data![i]}',
                style: TextStyle(fontSize: 16.sp, height: 1.4), // 减小字体大小和行高
                softWrap: true, // 启用自动换行
                overflow: TextOverflow.visible, // 允许文本可见
              ),
            ),
        ],
      ),
    );
  }
}
