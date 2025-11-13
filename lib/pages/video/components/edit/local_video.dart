import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_module/utils/tool/cx_tools.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'material_card.dart'; // 新增：引入卡片组件
import 'package:flutter_module/utils/tool/file_picker_util.dart'; // 新增：引入文件选择工具类
import 'package:flutter_module/utils/tool/perm_util.dart'; // 新增：引入权限工具类
import 'package:fluttertoast/fluttertoast.dart';
import 'dart:convert';

class LocalVideo extends StatefulWidget {
  final ValueChanged<bool?> onChanged;
  final List selectedItems;
  final Function(List)? onSelectedItemsChanged; // 新增：选中项变化的回调函数
  final bool isUploadOssFile;

  const LocalVideo({
    Key? key,
    required this.isUploadOssFile,
    required this.onChanged,
    required this.selectedItems,
    this.onSelectedItemsChanged, // 新增：选中项变化的回调函数
  }) : super(key: key);

  @override
  State<LocalVideo> createState() => _LocalVideoState();
}

class _LocalVideoState extends State<LocalVideo> {
  List videoList = [];
  bool _isLoading = false; // 新增：加载状态

  @override
  void initState() {
    super.initState();
    // 初始化时加载本地文件列表
    _loadLocalFiles();
  }

  /// 加载本地文件列表
  Future<void> _loadLocalFiles() async {
    try {
      // 这里可以从本地存储或缓存中加载之前选择的文件
      // 暂时为空实现，后续可以根据需要扩展
      print('加载本地文件列表');
    } catch (e) {
      print('加载本地文件列表失败: $e');
    }
  }

  /// 直接选择图片和视频文件
  Future<void> _showFilePickerDialog() async {
    try {
      // 直接调用文件选择，支持图片和视频
      await _pickFiles();
    } catch (e) {
      print('选择文件失败: $e');
      Fluttertoast.showToast(msg: '选择文件失败');
    }
  }

  /// 选择所有文件
  Future<void> _pickFiles() async {
    try {
      setState(() {
        _isLoading = true;
      });

      // 首先检查媒体访问权限（针对Android 13+）
      bool hasPermission = await PermUtil.mediaAccessPerm();
      if (!hasPermission) {
        Fluttertoast.showToast(msg: '需要媒体访问权限才能选择本地文件');
        setState(() {
          _isLoading = false;
        });
        return;
      }

      print('开始选择文件...');
      // 使用文件选择工具类选择所有文件
      List<String> filePaths = [];
      try {
        filePaths = await FilePickerUtil.pickFiles(
          fileType: FilePickerType.all,
          maxFiles: 30, // 最多选择30个文件
          context: context,
        );
        print('选择文件成功，文件数量: ${filePaths.length}');
      } catch (e) {
        print('选择文件时出错: $e');
        Fluttertoast.showToast(msg: '选择文件失败，请重试');
        setState(() {
          _isLoading = false;
        });
        return;
      }

      if (filePaths.isNotEmpty) {
        // 获取文件信息
        List<Map<String, dynamic>> filesInfo =
            await FilePickerUtil.getFilesInfo(filePaths);

        // 转换为视频列表格式
        List<Map<String, dynamic>> newVideos = [];
        for (Map<String, dynamic> fileInfo in filesInfo) {
          // 只处理图片和视频文件
          if (fileInfo['isImage'] == true || fileInfo['isVideo'] == true) {
            if (!widget.isUploadOssFile) {
              FilePickerUtil.uploadFile(fileInfo['path']);
            }

            // 生成唯一的video_id
            String videoId = 'local_${DateTime.now().millisecondsSinceEpoch}_${fileInfo['name']}';

            // 处理视频文件转码
            String processedVideoPath = fileInfo['path'];
            if (fileInfo['isVideo'] == true) {
              try {
                print('开始处理视频文件: ${fileInfo['name']}');
                // 使用智能转码，只对需要转码的视频进行转码
                processedVideoPath = await FilePickerUtil.smartTranscodeVideo(fileInfo['path']);
                print('视频处理完成: ${fileInfo['name']} -> $processedVideoPath');
              } catch (e) {
                print('视频转码失败，使用原文件: ${fileInfo['name']}, 错误: $e');
                // 转码失败时使用原文件
                processedVideoPath = fileInfo['path'];
              }
            }
            if (fileInfo['isImage'] == true) {
              try {
                print('开始转换图片为视频: ${fileInfo['name']}');
                processedVideoPath = await FilePickerUtil.convertImageToVideo(fileInfo['path']);
                if (processedVideoPath.isNotEmpty) {
                  // 转换成功后，重新获取文件信息
                  fileInfo = await FilePickerUtil.getFileInfo(processedVideoPath);
                  print('转换后文件信息: $fileInfo');
                } else {
                  print('图片转换失败，使用原文件');
                  processedVideoPath = fileInfo['path']; // 失败时使用原路径
                }
              } catch (e) {
                print('图片转换失败: $e');
                processedVideoPath = fileInfo['path']; // 捕获异常，使用原路径
              }
            }

            String url = '';
            if (widget.isUploadOssFile) {
              // 走上传ossfile的逻辑
              url = await FilePickerUtil.uploadFile(processedVideoPath);
            }

            // 生成缩略图
            String thumbnailPath = await FilePickerUtil.generateThumbnail(processedVideoPath);
            print('生成缩略图: ${fileInfo['name']} -> $thumbnailPath');

            print('thumbnailPath------${thumbnailPath}');

            // 构建 videoItem 时安全处理 duration，确保完全避免 null 引用，并添加全面日志和异常处理
            int safeDuration = 0; // 默认时长为 0
            if (fileInfo.containsKey('duration') &&
                fileInfo['duration'] != null &&
                fileInfo['duration'] is num) {
              try {
                safeDuration =
                    (fileInfo['duration'] as num).ceil().toInt(); // 转换为整数并向上取整
                print('视频时长获取成功: $safeDuration 秒');
              } catch (e) {
                print('解析视频时长失败，使用默认值 0: $e');
              }
            } else {
              print('视频时长键不存在、为 null 或类型不匹配，使用默认值 0');
            }
            Map<String, dynamic> videoItem = {
              'video_id': videoId,
              'video_name': fileInfo['name'],
              'cover_url': thumbnailPath,
              'video_url': url.isEmpty ? processedVideoPath : url,
              'video_size': fileInfo['size'] ?? 0,
              'isImage': false,
              'isVideo': true,
              'video_duration': safeDuration,
              'thumbnail': thumbnailPath,
              'local': true,
            };

            newVideos.add(videoItem);
            print('videoItem---${videoItem}');
          }
        }

        // 更新视频列表
        setState(() {
          videoList.addAll(newVideos);
        });

        // Fluttertoast.showToast(msg: '已选择 ${newVideos.length} 个文件');
        print('选择的文件: $filePaths');
      }
    } catch (e) {
      print('选择文件失败: $e');
      Fluttertoast.showToast(msg: '选择文件失败: $e');
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: EdgeInsets.only(left: 12.w, right: 12.w),
          child: InkWell(
            onTap: _isLoading ? null : _showFilePickerDialog, // 新增：加载时禁用点击
            child: Container(
              height: 80.h,
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12.r),
                  color: _isLoading
                      ? Color(0xFFE0E0E0)
                      : Color(0xFFF7F8FA) // 新增：加载时改变颜色
                  ),
              child: Center(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _isLoading
                        ? SizedBox(
                            width: 16.w,
                            height: 16.w,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                  Color(0xFF666666)),
                            ),
                          )
                        : Icon(Icons.file_upload_outlined),
                    SizedBox(width: 4.w),
                    Text(
                      _isLoading ? '正在处理...' : '选择本地文件',
                      style: TextStyle(
                          color: Color(0xFF666666),
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w500),
                    )
                  ],
                ),
              ),
            ),
          ),
        ),
        Expanded(
            child: SingleChildScrollView(
          child: Column(
            children: [
              // 新增：空状态显示
              if (videoList.isEmpty && !_isLoading)
                Container(
                  padding: EdgeInsets.symmetric(vertical: 40.h),
                  child: Column(
                    children: [
                      Icon(
                        Icons.folder_open_outlined,
                        size: 48.w,
                        color: Color(0xFFCCCCCC),
                      ),
                      SizedBox(height: 16.h),
                      Text(
                        '暂无本地文件',
                        style: TextStyle(
                          color: Color(0xFF999999),
                          fontSize: 14.sp,
                        ),
                      ),
                      SizedBox(height: 8.h),
                      Text(
                        '点击上方按钮选择本地图片或视频',
                        style: TextStyle(
                          color: Color(0xFFCCCCCC),
                          fontSize: 12.sp,
                        ),
                      ),
                    ],
                  ),
                ),
              if (videoList.isNotEmpty)
                Row(
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: [
                    SizedBox(width: 12.h),
                    Column(
                      children: [
                        SizedBox(height: 24.h),
                        Text('本地素材&拆分片段',
                            style: TextStyle(
                                color: Colors.black,
                                fontSize: 14.sp,
                                fontWeight: FontWeight.w500)),
                        SizedBox(height: 8.h)
                      ],
                    )
                  ],
                ),
              // 文件列表
              if (videoList.isNotEmpty)
                Align(
                  alignment: Alignment.centerLeft, // 强制左对齐
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12.w),
                    child: Wrap(
                      spacing: 4.w,
                      runSpacing: 4.h,
                      alignment: WrapAlignment.start, // 设置对齐方式为从左边开始
                      crossAxisAlignment: WrapCrossAlignment.start, // 设置交叉轴对齐方式
                      textDirection: TextDirection.ltr, // 强制从左到右的文本方向
                      runAlignment: WrapAlignment.start, // 设置行对齐方式为从左边开始
                      children: List.generate(
                        videoList.length,
                        (index) => SizedBox(
                          width: (MediaQuery.of(context).size.width - 32.w) /
                              3, // 3列布局
                          child: MaterialCard(
                            data: videoList[index],
                            // 修改：判断当前对象是否被选中，使用video_id判断唯一性
                            isChecked: widget.selectedItems.any((item) =>
                                item['video_id'] ==
                                videoList[index]['video_id']),
                            onChanged: (checked) {
                              setState(() {
                                if (checked == true) {
                                  // 只添加未包含的对象
                                  if (!widget.selectedItems.any((item) =>
                                      item['video_id'] ==
                                      videoList[index]['video_id'])) {
                                    widget.selectedItems.add(videoList[index]);
                                    print(
                                        '添加选中项: ${videoList[index]['video_name']}');
                                  }
                                } else {
                                  // 删除video_id相同的项
                                  widget.selectedItems.removeWhere((item) =>
                                      item['video_id'] ==
                                      videoList[index]['video_id']);
                                  print(
                                      '移除选中项: ${videoList[index]['video_name']}');
                                }
                              });

                              // 回调通知父组件选中项发生变化
                              if (widget.onSelectedItemsChanged != null) {
                                widget.onSelectedItemsChanged!(
                                    List.from(widget.selectedItems));
                                print(
                                    '通知父组件选中项变化，当前选中数量: ${widget.selectedItems.length}');
                              }

                              // 新增：选择/取消选择素材后重新计算总时长
                              // _calculateSelectedItemsDuration();
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        )),
      ],
    );
  }
}
