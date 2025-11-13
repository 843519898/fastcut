import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_module/pages/video/components/removalp/GIF_select_dialog.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter/services.dart';
import 'dart:io';
import 'package:flutter_module/utils/tool/resolve_cdn.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:flutter_module/utils/tool/cx_tools.dart';
import 'package:flutter_module/pages/video/components/removalp/border_image_dialog.dart';
import 'package:flutter_module/pages/video/components/removalp/LUT_select_dialog.dart';

// VoiceSelectDialog 是一个底部弹窗组件，用于选择人声类型
class RemovalpEditDialog extends StatefulWidget {
  // item 用于接收外部传入的数据，类型为 Map，必须传递
  final List<dynamic> selectedRemovalp;
  static Function? onOk;  // 添加静态onOk回调
  final bool isShowUpload;
  final int videoDuration;
  final Function(List<dynamic>, dynamic)? onSelectedItemChange; // 添加实时回调函数
  final Function(dynamic)? onUploadVideo;

  // 构造函数，item 为必传参数
  const RemovalpEditDialog({
    Key? key, 
    required this.selectedRemovalp, 
    required this.isShowUpload,
    required this.videoDuration,
    this.onSelectedItemChange,
    this.onUploadVideo,
  }) : super(key: key);

  // 静态方法，用于弹出底部弹窗，并将item传递给弹窗组件
  static Future<void> show(
      BuildContext context,
      selectedRemovalp, videoDuration, {
      required Function(dynamic, dynamic) onOk,
      Function(List<dynamic>, dynamic)? onSelectedItemChange,
      Function(dynamic)? onUploadVideo,
      Function(dynamic)? onGetExportTime
      }) async {
    RemovalpEditDialog.onOk = onOk;
    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      constraints: BoxConstraints(maxHeight: 250.h),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
      ),
      // 通过命名参数将item传递给VoiceSelectDialog
      builder: (BuildContext context) => RemovalpEditDialog(
        selectedRemovalp: selectedRemovalp,
        isShowUpload: false,
        videoDuration: videoDuration,
        onSelectedItemChange: onSelectedItemChange,
        onUploadVideo: onUploadVideo,
      ),
    );
  }

  @override
  State<RemovalpEditDialog> createState() => _RemovalpEditDialogState();
}

class _RemovalpEditDialogState extends State<RemovalpEditDialog> {
  // selectedItem 现在存储整个对象（Map），而不是只存name
  List<dynamic> selectedItem = [];
  List<dynamic> removalpList = [];
  String videoDuration = '0分0秒';

  // 将"X分Y秒"格式转换为总秒数
  int parseTimeStringToSeconds(String timeString) {
    // 使用正则表达式匹配"X分Y秒"格式
    final RegExp regex = RegExp(r'(\d+)分(\d+)秒');
    final Match? match = regex.firstMatch(timeString);
    
    if (match != null) {
      int minutes = int.parse(match.group(1) ?? '0');
      int seconds = int.parse(match.group(2) ?? '0');
      return minutes * 60 + seconds;
    }
    
    return 0; // 如果解析失败，返回0
  }

  // 计算预测时间的方法
  int calculatePredictedTime() {
    if (widget.videoDuration <= 0) return 0;
    
    int baseTime = widget.videoDuration;
    
    // 检查是否有1:1时间的特效（画中画、滤镜、贴纸、抽帧、边框、扫光）
    List<String> oneToOneEffects = ['画中画', '滤镜', '贴纸', '抽帧', '边框', '扫光'];
    bool hasOneToOneEffect = selectedItem.any((item) => 
      oneToOneEffects.contains(item['name'])
    );
    
    if (hasOneToOneEffect) {
      // 如果有1:1时间的特效，时间就是原视频时间
      baseTime = widget.videoDuration;
    }
    
    // 检查变速特效，加原时间的1/10
    if (selectedItem.any((item) => item['name'] == '变速')) {
      baseTime += (widget.videoDuration / 10).round();
    }
    
    // 检查特效音，加原时间的1/10
    if (selectedItem.any((item) => item['name'] == '特效音')) {
      baseTime += (widget.videoDuration / 10).round();
    }
    
    // 如果是iOS平台，乘以2/3
    if (Platform.isIOS) {
      baseTime = (baseTime / 2).round();
    }
    
    return baseTime;
  }

  void updateVideoDuration() {
    if (widget.videoDuration > 0) {
      int predictedSeconds = calculatePredictedTime();
      int minutes = predictedSeconds ~/ 60;
      int seconds = predictedSeconds % 60;
      setState(() {
        videoDuration = '${minutes}分${seconds}秒';
      });
    }
  }

  @override
  void initState() {
    super.initState();
    initRemovalp();
    setState(() {
      selectedItem = jsonDecode(jsonEncode(widget.selectedRemovalp));
    });
    updateVideoDuration();
  }

  @override
  void didUpdateWidget(RemovalpEditDialog oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoDuration != widget.videoDuration) {
      updateVideoDuration();
    }
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> initRemovalp() async {
    final fgPath = await downloadToLocal('https://todobar.oss-cn-shenzhen.aliyuncs.com/video/front1.mp4', 'front1.mp4');
    // 新增：将Cinnabar.cube保存到本地，并获取路径
    String cinnabarLutPath = await copyLutAssetToLocal('asset/LUT/Cinnabar.cube');
    print('Cinnabar.cube本地路径: ' + cinnabarLutPath);

    String cinnabarGifPath = await copyLutAssetToLocal('asset/GIF/gif_1.gif');
    print('gif本地路径: ' + cinnabarLutPath);

    final dingAudio = await downloadToLocal('https://bigdata-chanjian-live-video-prod.limayao.com/ai_clips/music3/ding.mp3?OSSAccessKeyId=LTAI5tJhEsUVAJZLJMGgErLg&Expires=4865587046&Signature=qQwj%2FNnuRjg1LeozKClOFtvMCCY%3D', 'audio_ding.mp4');

    String borderImagePath = await copyLutAssetToLocal('asset/borderImage/border_1.png');
    print('borderImagefPath本地路径: ' + borderImagePath);

    setState(() {
      removalpList = [
        {
          'name': '画中画',
          'icon': resolveCDN('@cdn?bd3a6e012679'),
          'localUrl': fgPath
        },
        {
          'name': '滤镜',
          'icon': resolveCDN('@cdn?3d8c3ebfb457'),
          'localUrl': cinnabarLutPath
        },
        {
          'name': '变速',
          'icon': resolveCDN('@cdn?8ee5c179b654'),
          'localUrl': ''
        },
        {
          'name': '贴纸',
          'icon': resolveCDN('@cdn?1f9ac613fb51'),
          'localUrl': cinnabarGifPath
        },
        {
          'name': '特效音',
          'icon': resolveCDN('@cdn?d4a51c56b019'),
          'localUrl': dingAudio
        },
        {
          'name': '抽帧',
          'icon': resolveCDN('@cdn?429e6994496d'),
          'localUrl': ''
        },
        {
          'name': '边框',
          'icon': resolveCDN('@cdn?6fefc7a77e0e'),
          'localUrl': borderImagePath
        },
        {
          'name': '扫光',
          'icon': resolveCDN('@cdn?edf12c0817db'),
          'localUrl': ''
        },
        {
          'name': 'MD5',
          'icon': resolveCDN('@cdn?b68722474165'),
          'localUrl': ''
        }
      ];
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

  // 构建弹窗内容
  Widget contextWidget() {

    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
          color: Color(0xFF262626)
      ),
      child: Column(
        children: [
          SizedBox(height: 4.h),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (selectedItem.isEmpty)
                Text('自定义对视频去重的方式', style: TextStyle(color: Color.fromRGBO(235, 235, 245, 0.6), fontSize: 12.sp)),
              if (selectedItem.isNotEmpty)
                Row(
                  children: [
                    Text('已选', style: TextStyle(color: Color.fromRGBO(235, 235, 245, 0.6), fontSize: 12.sp)),
                    SizedBox(width: 4.w),
                    Text(selectedItem.length.toString(), style: TextStyle(color: Colors.white, fontSize: 12.sp)),
                    SizedBox(width: 4.w),
                    Text('种去重方式，预计导出所需时间：', style: TextStyle(color: Color.fromRGBO(235, 235, 245, 0.6), fontSize: 12.sp)),
                    Text(videoDuration, style: TextStyle(color: Colors.white, fontSize: 12.sp)),
                  ],
                ),
              InkWell(
                onTap: () async {
                  final fgPath = await downloadToLocal(
                      'https://todobar.oss-cn-shenzhen.aliyuncs.com/video/front1.mp4',
                      'front1.mp4');
                  final dingAudio = await downloadToLocal(
                      'https://bigdata-chanjian-live-video-prod.limayao.com/ai_clips/music3/ding.mp3?OSSAccessKeyId=LTAI5tJhEsUVAJZLJMGgErLg&Expires=4865587046&Signature=qQwj%2FNnuRjg1LeozKClOFtvMCCY%3D',
                      'audio_ding.mp4');
                  setState(() {
                    selectedItem = [
                      {
                        'name': '画中画',
                        'icon': resolveCDN('@cdn?bd3a6e012679'),
                        'localUrl': fgPath
                      },
                      {
                        'name': '特效音',
                        'icon': resolveCDN('@cdn?d4a51c56b019'),
                        'localUrl': dingAudio
                      },
                      {'name': '抽帧', 'icon': resolveCDN('@cdn?429e6994496d'), 'localUrl': ''},
                      {'name': '扫光', 'icon': resolveCDN('@cdn?edf12c0817db'), 'localUrl': ''},
                      {'name': 'MD5', 'icon': resolveCDN('@cdn?b68722474165'), 'localUrl': ''}
                    ];
                    updateVideoDuration(); // 重新计算时间
                  });
                },
                child: Row(
                  children: [
                    Image.network(resolveCDN('@cdn?4a2cba510d12'), width: 12.w, height: 12.h),
                    SizedBox(width: 4.w),
                    Text('重置', style: TextStyle(color: Color.fromRGBO(235, 235, 245, 0.3), fontSize: 12.sp))
                  ],
                ),
              )
            ],
          ),
          SizedBox(height: 16.h),
          SizedBox(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: List.generate(removalpList.length, (index) {
                  // 用Stack实现渐变边框效果
                  return InkWell(
                    onTap: () {
                      setState(() {
                        // 获取当前项的对象
                        Map<String, dynamic> currentItem = removalpList[index];
                        String name = currentItem['name'];
                        // 判断selectedItem中是否已存在该name的对象
                        int existIndex = selectedItem.indexWhere((item) => item['name'] == name);
                        if (name == '边框') {
                          // 查找是否已存在边框项
                          final existingBorder = selectedItem.firstWhere(
                            (element) => element['name'] == '边框',
                            orElse: () => {},
                          );
                          BorderImageDialog.show(
                            context, 
                            existingBorder['selectItem'] ?? {
                              'name': '无边框',
                              'id': 0,
                              'value': ''
                            },
                            onOk: (item) async {
                            if (item['id'] == 0) {
                              setState(() {
                                // 如果id为0，移除该项
                                selectedItem.removeWhere((element) => element['name'] == '边框');
                                widget.onSelectedItemChange?.call(selectedItem, name);
                                updateVideoDuration(); // 重新计算时间
                              });
                            } else {
                              String borderImagePath = await copyLutAssetToLocal('asset/borderImage/${item['value']}');
                              setState(() {
                                // 查找是否已存在边框项
                                int existingIndex = selectedItem.indexWhere((element) => element['name'] == '边框');
                                if (existingIndex != -1) {
                                  selectedItem[existingIndex]['localUrl'] = borderImagePath;
                                  selectedItem[existingIndex]['selectItem'] = item;
                                } else {
                                  // 如果不存在，添加新项
                                  selectedItem.add({
                                    'name': '边框',
                                    'icon': resolveCDN('@cdn?6fefc7a77e0e'),
                                    'localUrl': borderImagePath,
                                    'selectItem': item
                                  });
                                }
                                widget.onSelectedItemChange?.call(selectedItem, name);
                                updateVideoDuration(); // 重新计算时间
                              });
                            }
                          });
                        } else if (name == '滤镜') {
                          // 查找是否已存在滤镜项
                          final existingLut = selectedItem.firstWhere(
                            (element) => element['name'] == '滤镜',
                            orElse: () => {},
                          );
                          LutSelectDialog.show(
                            context, 
                            existingLut['selectItem'] ?? {
                              'name': '无滤镜',
                              'id': 0,
                              'value': ''
                            }, 
                            onOk: (item) async {
                            if (item['id'] == 0) {
                              setState(() {
                                // 如果id为0，移除该项
                                selectedItem.removeWhere((element) => element['name'] == '滤镜');
                                widget.onSelectedItemChange?.call(selectedItem, name);
                                updateVideoDuration(); // 重新计算时间
                              });
                            } else {
                              String LUTPath = await copyLutAssetToLocal('asset/LUT/${item['value']}');
                              setState(() {
                                // 查找是否已存在滤镜项
                                int existingIndex = selectedItem.indexWhere((element) => element['name'] == '滤镜');
                                if (existingIndex != -1) {
                                  // 如果存在，只更新localUrl
                                  selectedItem[existingIndex]['localUrl'] = LUTPath;
                                  selectedItem[existingIndex]['selectItem'] = item;
                                } else {
                                  // 如果不存在，添加新项
                                  selectedItem.add({
                                    'name': '滤镜',
                                    'icon': resolveCDN('@cdn?3d8c3ebfb457'),
                                    'localUrl': LUTPath,
                                    'selectItem': item
                                  });
                                }
                                widget.onSelectedItemChange?.call(selectedItem, name);
                                updateVideoDuration(); // 重新计算时间
                              });
                            }
                          });
                        } else if (name == '贴纸') {
                          // 查找是否已存在贴纸项
                          final existingGif = selectedItem.firstWhere(
                            (element) => element['name'] == '贴纸',
                            orElse: () => {},
                          );
                          GifSelectDialog.show(
                            context, 
                            existingGif['selectItem'] ?? {
                              'name': '无贴纸',
                              'id': 0,
                              'value': ''
                            }, 
                            onOk: (item) async {
                            if (item['id'] == 0) {
                              setState(() {
                                // 如果id为0，移除该项
                                selectedItem.removeWhere((element) => element['name'] == '贴纸');
                                widget.onSelectedItemChange?.call(selectedItem, name);
                                updateVideoDuration(); // 重新计算时间
                              });
                            } else {
                              String GIFPath = await copyLutAssetToLocal('asset/GIF/${item['value']}');
                              setState(() {
                                // 查找是否已存在贴纸项
                                int existingIndex = selectedItem.indexWhere((element) => element['name'] == '贴纸');
                                if (existingIndex != -1) {
                                  // 如果存在，只更新localUrl
                                  selectedItem[existingIndex]['localUrl'] = GIFPath;
                                  selectedItem[existingIndex]['selectItem'] = item;
                                } else {
                                  // 如果不存在，添加新项
                                  selectedItem.add({
                                    'name': '贴纸',
                                    'icon': resolveCDN('@cdn?1f9ac613fb51'),
                                    'localUrl': GIFPath,
                                    'selectItem': item
                                  });
                                }
                                widget.onSelectedItemChange?.call(selectedItem, name);
                                updateVideoDuration(); // 重新计算时间
                              });
                            }
                          });

                        } else {
                          if (existIndex != -1) {
                            // 已选中则移除
                            selectedItem.removeAt(existIndex);
                            widget.onSelectedItemChange?.call(selectedItem, name);
                            updateVideoDuration(); // 重新计算时间
                          } else {
                            if (name == '变速') {
                              Fluttertoast.showToast(
                                msg: '已启用1.1x变速导出后查看效果',
                                toastLength: Toast.LENGTH_SHORT,
                                gravity: ToastGravity.CENTER,
                                timeInSecForIosWeb: 1,
                                textColor: Colors.white,
                                fontSize: 16.0,
                                backgroundColor: Colors.black,
                              );
                            }
                            if (name == '特效音') {
                              Fluttertoast.showToast(
                                msg: '特效音已运用导出后查看效果',
                                toastLength: Toast.LENGTH_SHORT,
                                gravity: ToastGravity.CENTER,
                                timeInSecForIosWeb: 1,
                                textColor: Colors.white,
                                fontSize: 16.0,
                                backgroundColor: Colors.black,
                              );
                            }
                            selectedItem.add(currentItem);
                            widget.onSelectedItemChange?.call(selectedItem, name);
                            updateVideoDuration(); // 重新计算时间
                          }
                        }

                      });
                    },
                    child: Container(
                      margin: EdgeInsets.only(right: 12.w),
                      child: Column(
                        children: [
                          // 用Stack包裹，选中时显示渐变边框
                          Stack(
                            alignment: Alignment.center,
                            children: [
                              // 选中时显示渐变边框（外层渐变，内层内容，内容不会被遮挡）
                              if (selectedItem.any((item) => item['name'] == removalpList[index]['name']))
                                Container(
                                  width: 56.w,
                                  height: 56.h,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(8.r),
                                    // 用渐变色做背景
                                    gradient: LinearGradient(
                                      colors: [Color(0xFF3F96FF), Color(0xFF753FFF)],
                                      begin: Alignment.centerLeft,
                                      end: Alignment.centerRight,
                                    ),
                                  ),
                                  // 用内边距形成2px边框
                                  child: Container(
                                    margin: EdgeInsets.all(2), // 2px边框宽度
                                    decoration: BoxDecoration(
                                      color: Color(0xFF2C2C2E),
                                      borderRadius: BorderRadius.circular(6.r), // 比外层小2px
                                    ),
                                    child: Center(
                                      child: Image.network(removalpList[index]['icon'], width: 24.w, height: 24.h),
                                    ),
                                  ),
                                )
                              else
                                // 未选中时只显示内容
                                Container(
                                  width: 56.w,
                                  height: 56.h,
                                  decoration: BoxDecoration(
                                    color: Color(0xFF2C2C2E),
                                    borderRadius: BorderRadius.circular(8.r),
                                  ),
                                  child: Center(
                                    child: Image.network(removalpList[index]['icon'], width: 24.w, height: 24.h),
                                  ),
                                ),
                            ],
                          ),
                          SizedBox(height: 8.h),
                          Center(
                            child: Text(removalpList[index]['name'], style: TextStyle(color: Color.fromRGBO(235, 235, 245, 0.6), fontSize: 12.sp)),
                          )
                        ],
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.only(top: 16.h, bottom: 12.h),
              child: InkWell(
                onTap: () {
                  int timeInSeconds = parseTimeStringToSeconds(videoDuration);
                  if (widget.isShowUpload) {
                    widget.onUploadVideo?.call(timeInSeconds);
                  } else {
                    RemovalpEditDialog.onOk?.call(selectedItem, timeInSeconds);
                    Navigator.of(context).pop();
                  }
                },
                child: Container(
                  height: 44.h,
                  // 增加背景渐变色，使用线性渐变从#4DA8FF到#884AFF
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(50.r),
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft, // 渐变起点为左侧
                      end: Alignment.centerRight,  // 渐变终点为右侧
                      colors: [
                        Color(0xFF4DA8FF), // 渐变起始色
                        Color(0xFF884AFF), // 渐变结束色
                      ],
                    ),
                  ),
                  child: Center(
                    child: Text(widget.isShowUpload ? '导出视频' : '确定', style: TextStyle(color: Colors.white, fontSize: 16.sp, fontWeight: FontWeight.w500)),
                  ),
                ),
              ),
            )
          )
        ],
      ),
    );
  }
}
