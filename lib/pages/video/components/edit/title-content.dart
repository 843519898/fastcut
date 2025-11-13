import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:characters/characters.dart';
import '../../../../utils/tool/resolve_cdn.dart';

class TitleContent extends StatefulWidget {

  const TitleContent({super.key});

  @override
  State<TitleContent> createState() => TitleContentState();
}

class TitleContentState extends State<TitleContent> {
  // 文本控制器，用于获取和设置TextField内容
  final TextEditingController _textController = TextEditingController();
  // 当前输入的字数
  int _currentLength = 0;

  @override
  void initState() {
    super.initState();
    // 监听文本变化，实时更新字数
    _textController.addListener(() {
      setState(() {
        _currentLength = _textController.text.characters.length;
      });
    });
  }

  @override
  void dispose() {
    // 释放控制器资源，防止内存泄漏
    _textController.dispose();
    super.dispose();
  }

  String getSelectItem() {
    return _textController.text;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
        width: double.infinity,
        child: Padding(
          padding: EdgeInsets.all(12),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('发布标题', style: TextStyle(color: Colors.black, fontSize: 16.sp, fontWeight: FontWeight.w500)),
                ],
              ),
              SizedBox(height: 8.h),
              Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                      border: Border.all(
                        color: Color(0xFFE5E6EB),
                        width: 1.w,
                      ),
                      borderRadius: BorderRadius.circular(8)
                  ),
                  child: Padding(
                    padding: EdgeInsets.only(left: 12.w, right: 12.w, bottom: 8.h),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          height: 70.h, // 固定高度
                          child: TextField(
                            controller: _textController, // 控制文本内容
                            maxLength: 100, // 限制最大输入字数为300
                            minLines: null, // 允许自动扩展
                            maxLines: null, // 允许多行
                            expands: true, // 填满父容器高度
                            style: TextStyle(
                              color: Color(0xFF1D2129), // 设置文本颜色为#1D2129
                              fontSize: 14.sp, // 设置字体大小为14.sp
                            ), // 设置输入文本样式
                            decoration: InputDecoration(
                              hintText: '请输入发布标题',
                              hintStyle: TextStyle(
                                color: Color(0xFF999999), // 设置提示文字颜色为#999999
                                fontSize: 14.sp, // 保持与输入文字一致的字号
                              ),
                              counterText: '', // 不使用默认的计数器，改为自定义
                              border: InputBorder.none, // 去掉下划线
                              enabledBorder: InputBorder.none, // 去掉下划线
                              focusedBorder: InputBorder.none, // 去掉下划线
                            ),
                            onChanged: (text) {
                              if (text.characters.length > 100) {
                                _textController.text = text.characters.take(100).toString();
                                _textController.selection = TextSelection.fromPosition(
                                  TextPosition(offset: 100),
                                );
                              }
                              setState(() {
                                _currentLength = _textController.text.characters.length;
                              });
                            },
                            onSubmitted: (text) {
                              // 只输出纯文本内容，去除颜色控制字符，方便调试
                              print('提交内容: $text');
                            },
                          ),
                        ),
                        // 显示字数统计
                        Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Padding(
                                padding: EdgeInsets.only(top: 4.h, right: 2.w),
                                child: Text(
                                  ' ${_currentLength}/100',
                                  style: TextStyle(color: Color(0xFF999999), fontSize: 12.sp),
                                ),
                              ),
                            ]
                        ),
                        SizedBox(height: 4.h)
                      ],
                    ),
                  )
              )
            ],
          ),
        )
    );
  }
}