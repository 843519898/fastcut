import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_module/routes/routes_change.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_module/pages/video/components/edit/material_select_dialog.dart';
import 'dart:io';

class TopMaterial extends StatefulWidget {
  final dynamic params;
  // 添加素材数量变化回调函数
  final Function? onMaterialCountChanged;
  // 添加获取文案字数的回调函数
  final Function? onGetWordCount;

  const TopMaterial({super.key, this.params, this.onMaterialCountChanged, this.onGetWordCount});

  @override
  State<TopMaterial> createState() => TopMaterialState();
}

class TopMaterialState extends State<TopMaterial>
    with WidgetsBindingObserver, RouteChangeMixin {
  List selectMaterial = [];
  bool _isSoundOn = false; // 声音开关状态

  /// 获取当前选中的素材
  List get getSelectMaterial => selectMaterial;

  /// 获取当前声音开关状态
  bool get isSoundOn => _isSoundOn;
  String digital_model_id = '';

  @override
  void initState() {
    super.initState();
    digital_model_id = widget.params?['digital_model_id'] ?? ''; // 数字人id
  }

  /// 根据文案字数计算建议时长（5个字1秒）
  double getSuggestedDuration() {
    try {
      if (widget.onGetWordCount != null) {
        final wordCount = widget.onGetWordCount!();
        // 按照5个字1秒的比例计算
        double suggestedDuration = wordCount / 5;
        // 确保最小8秒，最大60秒
        suggestedDuration = suggestedDuration.clamp(0, 3000);
        return suggestedDuration;
      }
    } catch (e) {
      print('获取文案字数失败: $e');
    }
    return 0; // 默认建议时长
  }

  // 手动更新建议时长的方法，供外部调用
  void updateSuggestedDuration() {
    if (mounted) {
      setState(() {
        // 触发重建以更新建议时长显示
      });
    }
  }

  void openMaterialDialog(product_id) {
    MaterialSelectDialog.show(context, selectMaterial, product_id != null ? {'product_id_str': product_id} : {},
        '', getSuggestedDuration(), 0, digital_model_id != '', '确认素材',onOk: (selectedItems, audioVideoDuration) {
      print(selectedItems);
      setState(() {
        selectMaterial = jsonDecode(jsonEncode(selectedItems));
      });
      // 素材数量变化时通知父组件
      if (widget.onMaterialCountChanged != null) {
        widget.onMaterialCountChanged!();
      }
    }, onClose: () {});
  }

  bool _isLocalFile(obj) {
    if (obj.containsKey('local')) {
      return true;
    } else {
      return false;
    }
  }

  // 自定义带icon的switch组件
  Widget _buildSoundSwitch() {
    return GestureDetector(
      onTap: () {
        // setState(() {
        //   _isSoundOn = !_isSoundOn;
        // });
        // 这里可以添加实际的声音控制逻辑
      },
      child: AnimatedContainer(
        duration: Duration(milliseconds: 200),
        width: 44.w,
        height: 24.h,
        padding: EdgeInsets.symmetric(horizontal: 4.w),
        decoration: BoxDecoration(
          color:
              _isSoundOn ? Color(0xFF4DA8FF) : Color(0xFFE5E6EB), // 开为绿色，关为灰色
          borderRadius: BorderRadius.circular(12.r), // 圆角8
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            // 滑块
            AnimatedAlign(
              duration: Duration(milliseconds: 200),
              alignment:
                  _isSoundOn ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                width: 18.w,
                height: 18.h,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10.r), // 圆角8
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.08),
                      blurRadius: 2,
                    ),
                  ],
                ),
                child: Center(
                  child: Icon(
                    Icons.volume_up,
                    color: _isSoundOn ? Color(0xFF4DA8FF) : Color(0xFFB0B0B0),
                    size: 16.w,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // 是否口播数字人 不显示素材选择
    final hasDigitalModel = widget.params?['type'] == 'createPeopleLive';

    return Container(
        decoration: BoxDecoration(color: Colors.white),
        child: Padding(
          padding:
              EdgeInsets.only(top: 8.h, bottom: 8.h, right: 12.w, left: 12.w),
          child: hasDigitalModel
              ? Stack(
                  children: [
                    // 返回按钮在左侧
                    Positioned(
                      left: 0,
                      top: 0,
                      bottom: 0,
                      child: InkWell(
                        onTap: () => Navigator.pop(context),
                        child: const Icon(
                          Icons.arrow_back_ios,
                          color: Colors.black,
                          size: 24,
                        ),
                      ),
                    ),
                    // 标题在屏幕中间
                    Center(
                      child: Text(
                        '编辑页',
                        style: TextStyle(
                          color: Colors.black,
                          fontSize: 18.sp,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                )
              : Row(
                  children: [
                    InkWell(
                      onTap: () => Navigator.pop(context),
                      child: const Icon(
                        Icons.arrow_back_ios,
                        color: Colors.black,
                        size: 24,
                      ),
                    ),
                    // 原有的素材选择内容，只在没有数字人模型ID时显示
                    if (selectMaterial.isEmpty)
                      Expanded(
                          child: GestureDetector(
                        onTap: () {
                          openMaterialDialog(null);
                        },
                        child: Row(
                          children: [
                            Expanded(
                                child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('未选择素材',
                                    style: TextStyle(
                                        color: Colors.black,
                                        fontSize: 20.sp,
                                        fontWeight: FontWeight.w500)),
                                Text(getSuggestedDuration() != 0 ? '建议时长${getSuggestedDuration().toStringAsFixed(0)}秒，视频效果更佳' : '建议片段时长与文案匹配，视频效果更佳',
                                    style: TextStyle(
                                        color: Color(0xFF86909C),
                                        fontSize: 12.sp,
                                        fontWeight: FontWeight.w400))
                              ],
                            )),
                            InkWell(
                              child: Text('添加',
                                  style: TextStyle(
                                      color: Colors.black,
                                      fontSize: 16.sp,
                                      fontWeight: FontWeight.w500)),
                            )
                          ],
                        ),
                      )),
                    if (selectMaterial.isNotEmpty)
                      Expanded(
                          child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Row(
                                children: List.generate(
                                  selectMaterial.length > 3
                                      ? 3
                                      : selectMaterial
                                          .length, // 只显示前三个素材，如果不足三个则全部显示
                                  (index) {
                                    final item = selectMaterial[index];
                                    return Padding(
                                      padding: EdgeInsets.only(right: 4.w),
                                      child: ClipRRect(
                                        borderRadius:
                                            BorderRadius.circular(4.r),
                                        child: Container(
                                          width: 40.w,
                                          height: 40.h,
                                          decoration: BoxDecoration(
                                              borderRadius:
                                                  BorderRadius.circular(4.r)),
                                          // 这里显示素材的封面图片
                                          child: _isLocalFile(item) ? Image.file(
                                            File(item['cover_url']),
                                            fit: BoxFit.cover, width: 40.w,
                                            height: 40.h) : Image.network(
                                            item['cover_url'],
                                            width: 40.w,
                                            height: 40.h,
                                            fit: BoxFit.cover,
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                              SizedBox(width: 4.w),
                              Text('${selectMaterial.length}个片段',
                                  style: TextStyle(
                                      color: Color(0xFF86909C),
                                      fontSize: 10.sp))
                            ],
                          ),
                          Row(
                            children: [
                              // 声音开关，右边是开，左边是关
                              _buildSoundSwitch(),
                              SizedBox(width: 8.w), // 开关与编辑片段按钮间距
                              InkWell(
                                onTap: () {
                                  openMaterialDialog(null);
                                },
                                child: Container(
                                  width: 72.w,
                                  height: 24.h,
                                  decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(8.r),
                                      color: Color(0xFFF2F3F5)),
                                  child: Center(
                                    child: Text('编辑片段',
                                        style: TextStyle(
                                            color: Color(0xFF4E5969),
                                            fontSize: 12.sp,
                                            fontWeight: FontWeight.w500)),
                                  ),
                                ),
                              )
                            ],
                          )
                        ],
                      ))
                  ],
                ),
        ));
  }
}
