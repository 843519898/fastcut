import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter/services.dart';
import 'dart:io';
import 'package:flutter_module/services/material.dart';
import 'package:flutter_module/utils/tool/resolve_cdn.dart';
import 'material_card.dart'; // 新增：引入卡片组件
import 'package:flutter_module/pages/video/components/edit/animated_tab_bar.dart'; // 新增：引入动画Tab组件
import 'package:flutter_module/components/full_screen_loading.dart'; // 新增：引入全屏加载组件
import 'package:ffmpeg_kit_flutter/ffprobe_kit.dart'; // 新增：引入FFprobeKit用于获取视频时长
import 'package:flutter_module/pages/video/components/edit/local_video.dart';
import 'package:flutter_module/services/video.dart';
import 'package:flutter_module/utils/track_event.dart';

// VoiceSelectDialog 是一个底部弹窗组件，用于选择人声类型
class MaterialSelectDialog extends StatefulWidget {
  // item 用于接收外部传入的数据，类型为 Map，必须传递
  final List materialList;
  static Function? onOk; // 添加静态onOk回调
  final Map product;
  final String audioVideo;
  final double videoDuration;
  final int menuIndex;
  static Function? onClose;
  final bool isUploadOssFile; // 本地视频是否上传oss
  final String submitButtonText;

  // 构造函数，item 为必传参数
  const MaterialSelectDialog(
      {Key? key,
      required this.materialList,
      required this.product,
      required this.audioVideo,
      required this.videoDuration,
      required this.menuIndex,
      required this.isUploadOssFile,
      required this.submitButtonText})
      : super(key: key);

  // 静态方法，用于弹出底部弹窗，并将item传递给弹窗组件
  static Future<void> show(
      BuildContext context,
      List item,
      Map product,
      String audioVideo, // 一键快剪传入的原视频音轨
      double videoDuration, // 传入视频推荐秒数
      int menuIndex,
      bool isUploadOssFile,
      String submitButtonText,
      {required Function(dynamic, dynamic) onOk,
      required Function() onClose}) async {
    print(item); // 打印传入的item，方便调试
    MaterialSelectDialog.onOk = onOk;
    MaterialSelectDialog.onClose = onClose;
    final result = await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
      ),
      builder: (BuildContext context) => MaterialSelectDialog(
          materialList: item,
          product: product,
          audioVideo: audioVideo,
          videoDuration: videoDuration,
          menuIndex: menuIndex,
          isUploadOssFile: isUploadOssFile,
          submitButtonText: submitButtonText),
    );
    if (result == null) {
      // onClose();
    }
  }

  @override
  State<MaterialSelectDialog> createState() => _MaterialSelectDialogState();
}

class _MaterialSelectDialogState extends State<MaterialSelectDialog>
    with TickerProviderStateMixin {
  String audioVideo = '';
  List menu = [
    {'name': '原创素材'},
    {'name': '本地视频'}
  ];
  int menuIndex = 0;
  late AnimationController _animationController;
  late Animation<double> _animation;
  List tagInfoList = [];
  List image_tag_infoList = [];
  int material_id = 0;
  int tag_id = 0;
  List videoList = [];
  // 新增：选中对象集合，原为Set<int> selectedIndexes = {};
  List selectedItems = [];
  int material_type = 0;
  String product_id = '';
  bool isLoading = false; // 新增：加载状态变量

  // 新增：定义TextEditingController用于绑定输入框
  final TextEditingController _searchController = TextEditingController();

  // 新增：音频视频时长和已选素材总时长
  double audioVideoDuration = 0.0;
  double selectedItemsTotalDuration = 0.0;

  @override
  void initState() {
    super.initState();
    setState(() {
      menuIndex = widget.menuIndex;
      selectedItems = jsonDecode(jsonEncode(widget.materialList));
      audioVideo = widget.audioVideo;
    });
    _animationController = AnimationController(
      duration: Duration(milliseconds: 300),
      vsync: this,
    );
    _animation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );

    setState(() {
      if (widget.product.containsKey('product_id_str')) {
        _searchController.text = widget.product['product_id_str'];
      }
    });
    if (_searchController.text.isNotEmpty) {
      getMaterialApi();
    }

    // 新增：初始化时获取音频视频时长和计算已选素材总时长
    _getAudioVideoDuration();
    _calculateSelectedItemsDuration();

    TrackEvent.report('OriginalMaterial', 'View', '', '', '{}');

  }

  @override
  void dispose() {
    // 释放controller资源，防止内存泄漏
    _searchController.dispose();
    _animationController.dispose();
    super.dispose();
  }

  // 新增：获取音频视频时长的方法
  Future<void> _getAudioVideoDuration() async {
    try {
      print('开始获取音频视频时长: $audioVideo');
      if (audioVideo.isNotEmpty) {
        final mediaInfo = await FFprobeKit.getMediaInformation(audioVideo);
        final duration = mediaInfo.getMediaInformation()?.getDuration();
        if (duration != null) {
          final durationInSeconds = double.tryParse(duration) ?? 0.0;
          setState(() {
            audioVideoDuration = durationInSeconds;
          });
          print('音频视频时长获取成功: ${audioVideoDuration}秒');
        } else {
          print('无法获取音频视频时长信息');
        }
      }
    } catch (e) {
      print('获取音频视频时长失败: $e');
    }
  }

  // 新增：计算已选素材总时长的方法
  void _calculateSelectedItemsDuration() {
    try {
      double totalDuration = 0.0;
      for (var item in selectedItems) {
        // 从video_duration字段获取时长（秒）
        final duration = item['video_duration'];
        if (duration != null) {
          // 如果duration是字符串，尝试转换为double
          if (duration is String) {
            totalDuration += double.tryParse(duration) ?? 0.0;
          } else if (duration is num) {
            totalDuration += duration.toDouble();
          }
        }
      }
      setState(() {
        selectedItemsTotalDuration = totalDuration;
      });
      print('已选素材总时长: ${selectedItemsTotalDuration}秒');
    } catch (e) {
      print('计算已选素材总时长失败: $e');
    }
  }

  Future<void> getMaterialApi() async {
    setState(() {
      isLoading = true; // 开始加载
    });
    // 通过controller获取输入框内容
    final searchStr = _searchController.text;
    final res = await getMaterialSearch({
      'need_all': 1,
      'search_str': searchStr, // 使用用户输入内容
    });
    res as Map;
    List arr = res['data']['list'] ?? [];
    if (arr.isNotEmpty) {
      print(arr[0]);
      product_id = arr[0]['product_id'];
      getDetailApi(arr[0]['tg_id'], arr[0]['material_type']);
    } else {
      setState(() {
        isLoading = false; // 没有数据时结束加载
      });
    }
  }

  void getDetailApi(material_tg_id, type) async {
    final res = await getMaterialDetail(
        {'material_tg_id': material_tg_id, 'material_type': type});
    res as Map;
    print(res['data']);
    setState(() {
      // 过滤掉tag_name等于"范例视频"的选项
      List originalTagInfo = res['data']['tag_info'] ?? [];
      tagInfoList =
          originalTagInfo.where((tag) => tag['tag_name'] != '范例视频').toList();
      // 同样过滤image_tag_info中tag_name等于"范例图文"的选项
      List originalImageTagInfo = res['data']['image_tag_info'] ?? [];
      image_tag_infoList = originalImageTagInfo
          .where((tag) => tag['tag_name'] != '范例图文')
          .toList();
      material_id = res['data']['base_info']['material_id'];
      // 设置默认tag_id，增加健壮性判断
      if (tagInfoList.isNotEmpty) {
        tag_id = tagInfoList[0]['tag_id'];
        material_type = 0;
      } else if (image_tag_infoList.isNotEmpty) {
        tag_id = image_tag_infoList[0]['tag_id'];
        material_type = 1;
      }
      getVideoMaterialListApi();
    });
  }

  void getVideoMaterialListApi() async {
    final res = await getVideoMaterialList({
      'material_id': material_id,
      'tag_id': tag_id,
      'material_type': material_type.toString(),
      'page': 1,
      'size': 500
    });
    res as Map;
    setState(() {
      videoList = res['data']['list'];
      isLoading = false; // 数据加载完成
    });
  }

  void onResetList() {
    setState(() {
      videoList = [];
      if (material_type == 0) {
        tag_id = tagInfoList[0]['tag_id'];
      } else {
        tag_id = image_tag_infoList[0]['tag_id'];
      }
    });
    getVideoMaterialListApi();
  }

  Future<void> onResetData() async {
    setState(() {
      material_type = 0;
      tag_id = 0;
      videoList = [];
    });
  }

  void deleteMaterial(item) {
    try {
      // 通过video_id唯一标识找到并移除对应素材
      setState(() {
        selectedItems
            .removeWhere((element) => element['video_id'] == item['video_id']);
      });
      // 新增：删除素材后重新计算总时长
      _calculateSelectedItemsDuration();
      print('已删除素材 video_id:  [${item['video_id']}]');
    } catch (e) {
      print('删除素材异常: ' + e.toString());
    }
  }

  String getSuggestedDuration() {
    if (audioVideoDuration > 0) {
      return audioVideoDuration.toStringAsFixed(0);
    } else {
      return widget.videoDuration.toStringAsFixed(0);
    }
  }

  String getVideoDurationText() {
    print('1111111------11111');
    print(selectedItems);
    String strStart = '已选时长：${selectedItemsTotalDuration.toStringAsFixed(0)} 秒';
    String strEnd = '';
    String videoDesc = '）';
    if (getSuggestedDuration() != '0') {
      strEnd = '（建议${getSuggestedDuration()}秒';
      if (selectedItemsTotalDuration <
          (double.parse(getSuggestedDuration()) - 2)) {
        videoDesc = '，轮播视频补足）';
      }
      if (selectedItemsTotalDuration >
          (double.parse(getSuggestedDuration()) + 2)) {
        videoDesc = '，超出会被截断）';
      }
      strEnd = strEnd + videoDesc;
    }
    return strStart + strEnd;
  }

  Widget _buildItem(item, index) {
    return GestureDetector(
      onTap: () {
        setState(() {
          menuIndex = index;
        });
      },
      child: Container(
          padding: EdgeInsets.only(left: 20.w, right: 20.w),
          height: 30.h,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Center(
                child: Text(item['name'],
                    style: TextStyle(
                        color: menuIndex == index
                            ? Colors.black
                            : Color(0xFF86909C),
                        fontSize: 16,
                        fontWeight: menuIndex == index
                            ? FontWeight.w500
                            : FontWeight.w400)),
              ),
              if (menuIndex == index)
                Positioned(
                    left: 25.w,
                    bottom: -2.h,
                    child: Container(
                      width: 18.w,
                      height: 2.h,
                      decoration: BoxDecoration(
                          color: Color(0xFF1C1C1E),
                          borderRadius: BorderRadius.circular(10.r)),
                    ))
            ],
          )),
    );
  }

  Widget _buildTagItem(item, index) {
    bool inSelect = tag_id == item['tag_id'];
    return InkWell(
      onTap: () {
        setState(() {
          tag_id = item['tag_id'];
        });
        getVideoMaterialListApi();
      },
      child: Padding(
        padding: EdgeInsets.only(right: 8.w),
        child: Container(
          height: 28.h,
          decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(50),
              color: inSelect ? Color(0xFFFFFFFF) : Color(0xFFF7F8FA),
              border: Border.all(
                  color: inSelect ? Color(0xFF1C1C1E) : Colors.transparent,
                  width: 1.w)),
          child: Padding(
            padding: EdgeInsets.only(left: 12.w, right: 12.w),
            child: Center(
              child: Text(
                item['tag_name'],
                style: TextStyle(
                    color: inSelect ? Color(0xFF1C1C1E) : Color(0xFF8E8E93),
                    fontSize: 12.sp),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () {
        FocusScope.of(context).unfocus();
      },
      child: ClipRRect(
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(16.r),
          topRight: Radius.circular(16.r),
        ),
        child: contextWidget(),
      ),
    );
  }

  // 构建弹窗内容
  Widget contextWidget() {
    return Container(
        color: Colors.white,
        child: Padding(
            padding: EdgeInsets.only(top: 12.h),
            child: Column(
              children: [
                Container(
                  height: 40.h,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                          child: Row(
                        children: [
                          ...List.generate(
                            menu.length,
                            (index) => _buildItem(menu[index], index),
                          ),
                        ],
                      )
                  ),
                  InkWell(
                    onTap: () {
                      Navigator.of(context).pop();
                      MaterialSelectDialog.onClose?.call();
                    },
                    child: Padding(
                      padding: EdgeInsets.only(left: 12.w),
                      child: Icon(Icons.clear_rounded, color: Color(0xFF999999), size: 24.sp),
                    ),
                  ),
                  SizedBox(width: 12.w),
                ],
              ),
            ),
            if (menuIndex == 0)
              Padding(
                    padding: EdgeInsets.only(top: 8.h, left: 12.w, right: 12.w),
                    child: Column(
                      children: [
                        Container(
                          height: 32.h,
                          decoration: BoxDecoration(
                              color: Color(0xFFF7F8FA),
                              borderRadius: BorderRadius.circular(40.r)),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.start,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              SizedBox(width: 8.w),
                              // 左侧图标
                              Image.network(resolveCDN('@cdn?2f127462ab4a'),
                                  width: 16.w, height: 16.h),
                              SizedBox(width: 8.w),
                              // 输入框自适应填满剩余空间
                              Expanded(
                                child: TextField(
                                  controller: _searchController, // 绑定controller
                                  decoration: InputDecoration(
                                    hintText: '输入商品链接/id或标题',
                                    border: InputBorder.none, // 去除默认下划线
                                    focusedBorder:
                                        InputBorder.none, // 去除聚焦时的下划线
                                    enabledBorder:
                                        InputBorder.none, // 去除可用状态下的下划线
                                    isDense: true,
                                    contentPadding:
                                        EdgeInsets.symmetric(vertical: 4.h),
                                    // 设置hintText样式：颜色#86909C，字重500，字号14
                                    hintStyle: TextStyle(
                                      color: Color(0xFF86909C),
                                      fontWeight: FontWeight.w500,
                                      fontSize: 12,
                                    ),
                                  ),
                                  style: TextStyle(fontSize: 12.sp),
                                  onChanged: (value) {
                                    try {
                                      print('用户输入：' + value);
                                    } catch (e) {
                                      print('输入处理异常：' + e.toString());
                                    }
                                  },
                                ),
                              ),
                              InkWell(
                                onTap: () async {
                                  FocusScope.of(context).unfocus();
                                  await onResetData();
                                  await getMaterialApi();
                                },
                                child: Padding(
                                  padding: EdgeInsets.only(left: 8, right: 8),
                                  child: Text('搜索',
                                      style: TextStyle(
                                          color: Colors.black,
                                          fontWeight: FontWeight.w500,
                                          fontSize: 12.sp)),
                                ),
                              )
                            ],
                          ),
                        )
                      ],
                    ),
                  ),
                if (image_tag_infoList.isNotEmpty &&
                    tagInfoList.isNotEmpty &&
                    menuIndex == 0)
                  AnimatedTabBar(
                    selectedIndex: material_type,
                    onTabChanged: (int index) {
                      setState(() {
                        material_type = index;
                      });
                      onResetList();
                    },
                  ),
                if (videoList.isNotEmpty && menuIndex == 0)
                  Padding(
                    padding: EdgeInsets.only(top: 8.h),
                    child: Row(
                      children: [
                        SizedBox(width: 12.w),
                        Expanded(
                            child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              if (material_type == 0)
                                ...List.generate(
                                  tagInfoList.length,
                                  (index) =>
                                      _buildTagItem(tagInfoList[index], index),
                                ),
                              if (material_type == 1)
                                ...List.generate(
                                  image_tag_infoList.length,
                                  (index) => _buildTagItem(
                                      image_tag_infoList[index], index),
                                ),
                            ],
                          ),
                        )),
                        SizedBox(width: 8.w),
                        if (audioVideoDuration > 0 || widget.videoDuration > 0)
                        InkWell(
                          onTap: () async {
                            final res = await getProductRandomMaterialList({
                              'product_id': product_id,
                              'duration_ms': audioVideoDuration > 0 ? (audioVideoDuration * 1000).round().toString() : widget.videoDuration.round().toString()
                            });
                            res as Map;
                            setState(() {
                              selectedItems = res['data'];
                            });
                            _calculateSelectedItemsDuration();
                          },
                          child: Row(
                            children: [
                              Container(
                                width: 2.w,
                                height: 12.h,
                                color: Color(0xFFF6F6F6),
                              ),
                              SizedBox(width: 8.w),
                              Image.network(resolveCDN('@cdn?9c7df8635d0f'),
                                  width: 18.w, height: 18.h),
                              SizedBox(width: 4.w),
                              Text('随机',
                                  style: TextStyle(
                                      color: Color(0xFF007AFF),
                                      fontSize: 12.sp,
                                      fontWeight: FontWeight.w500))
                            ],
                          ),
                        ),
                        SizedBox(width: 12.w),
                      ],
                    ),
                  ),
                // Loading状态显示
                if (isLoading && menuIndex == 0)
                  Expanded(
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 24.w,
                            height: 24.w,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.w,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                  Color(0xFF007AFF)),
                            ),
                          ),
                          SizedBox(height: 14.h),
                          Text(
                            '加载中...',
                            style: TextStyle(
                              fontSize: 14.sp,
                              color: Color(0xFF007AFF),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                // 空状态显示
                if (videoList.isEmpty && menuIndex == 0 && !isLoading)
                  Expanded(
                      child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Image.network(resolveCDN('@cdn?850c684bc8f8'),
                          width: 120.w, height: 120.h),
                      if (_searchController.text.isNotEmpty)
                        Column(
                          children: [
                            Text('未找到视频同款商品素材，你可以：',
                                style: TextStyle(
                                    color: Color(0xFF636366), fontSize: 14.sp)),
                            SizedBox(height: 8.h),
                            Container(
                              width: double.infinity,
                              padding: EdgeInsets.symmetric(horizontal: 40.w),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Text('1. 使用商品标题、链接/ID搜索素材',
                                      style: TextStyle(
                                          color: Color(0xFF636366),
                                          fontSize: 14.sp,
                                          fontWeight: FontWeight.w500)),
                                  SizedBox(height: 4.h),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text('2. 前往 ',
                                          style: TextStyle(
                                              color: Color(0xFF636366),
                                              fontSize: 14.sp,
                                              fontWeight: FontWeight.w500)),
                                      GestureDetector(
                                        onTap: () {
                                          setState(() {
                                            menuIndex = 1;
                                          });
                                        },
                                        child: Text('本地视频',
                                            style: TextStyle(
                                                color: Color(0xFF007AFF),
                                                fontSize: 14.sp,
                                                fontWeight: FontWeight.w500)),
                                      ),
                                      Text(' 上传素材',
                                          style: TextStyle(
                                              color: Color(0xFF636366),
                                              fontSize: 14.sp,
                                              fontWeight: FontWeight.w500)),
                                    ],
                                  ),
                                ],
                              ),
                            )
                          ],
                        )
                      else if (_searchController.text.isEmpty)
                        Text('搜索商品，即可查看原创素材',
                            style: TextStyle(
                                color: Color(0xFF636366), fontSize: 14.sp)),
                    ],
                  )),
                SizedBox(height: 8.h),
                if (videoList.isNotEmpty && menuIndex == 0)
                  Expanded(
                    child: SingleChildScrollView(
                    child: Column(
                      children: [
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
                                  width: (MediaQuery.of(context).size.width - 32.w) / 3, // 3列布局
                                  child: MaterialCard(
                                    data: videoList[index],
                                    // 修改：判断当前对象是否被选中，使用video_id判断唯一性
                                    isChecked: selectedItems.any((item) =>
                                        item['video_id'] ==
                                        videoList[index]['video_id']),
                                    onChanged: (checked) {
                                      setState(() {
                                        if (checked == true) {
                                          // 只添加未包含的对象
                                          if (!selectedItems.any((item) =>
                                              item['video_id'] ==
                                              videoList[index]['video_id'])) {
                                            selectedItems.add(videoList[index]);
                                          }
                                        } else {
                                          // 删除video_id相同的项
                                          selectedItems.removeWhere((item) =>
                                              item['video_id'] ==
                                              videoList[index]['video_id']);
                                        }
                                      });
                                      // 新增：选择/取消选择素材后重新计算总时长
                                      _calculateSelectedItemsDuration();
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
                if (menuIndex == 1)
                  Expanded(
                    child: LocalVideo(
                      isUploadOssFile: widget.isUploadOssFile,
                      onChanged: (item) {},
                      selectedItems: selectedItems,
                      onSelectedItemsChanged: (updatedSelectedItems) {
                        // 回调处理选中项变化
                        setState(() {
                          selectedItems.clear();
                          selectedItems.addAll(updatedSelectedItems);
                        });
                        // 重新计算总时长
                        _calculateSelectedItemsDuration();
                        print(
                            'LocalVideo选中项变化，当前选中数量: ${selectedItems.length}');
                      },
                    ),
                  ),
                SafeArea(
                    top: false,
                    child: Column(
                      children: [
                        Padding(
                          padding: EdgeInsets.only(
                              top: 14.h, left: 12.w, right: 12.w, bottom: 8.h),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  // 修改：动态显示已选总时长和建议时长
                                  Text(
                                    getVideoDurationText().toString(),
                                    style: TextStyle(
                                        color: selectedItemsTotalDuration <
                                                audioVideoDuration - 2
                                            ? Color(0xFFFF6B6B)
                                            : Color(0xFF86909C),
                                        fontSize: 12.sp),
                                  ),
                                  InkWell(
                                    child: Container(
                                      child: Center(
                                        child: Text('拖动调整排序',
                                            style: TextStyle(
                                                color: Color(0xFF4E5969),
                                                fontSize: 10.sp)),
                                      ),
                                    ),
                                  )
                                ],
                              ),
                              SizedBox(height: 12.h),
                              // 新增：横向排列展示已选中的素材图片，支持拖拽排序
                              Container(
                                height: 75.h, // 增加高度以容纳删除按钮
                                child: ReorderableListView.builder(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: selectedItems.length,
                                  // 新增：自定义拖拽时的卡片样式，让背景为透明
                                  proxyDecorator: (child, index, animation) {
                                    // 使用 Material 包裹，设置 color 为透明，去除阴影
                                    return Material(
                                      color: Colors.transparent, // 拖拽时背景透明
                                      elevation: 0, // 无阴影
                                      child: child,
                                    );
                                  },
                                  onReorder: (int oldIndex, int newIndex) {
                                    setState(() {
                                      if (newIndex > oldIndex) {
                                        newIndex -= 1;
                                      }
                                      final item =
                                          selectedItems.removeAt(oldIndex);
                                      selectedItems.insert(newIndex, item);
                                    });
                                    // 新增：拖拽排序后重新计算总时长
                                    _calculateSelectedItemsDuration();
                                  },
                                  itemBuilder: (context, index) {
                                    final item = selectedItems[index];
                                    bool isLocal = item.containsKey('local')
                                        ? true
                                        : false;
                                    final imageUrl = item['cover_url'] ?? '';

                                    return Container(
                                      padding:
                                          EdgeInsets.only(right: 8.w, top: 3.h),
                                      decoration: BoxDecoration(
                                          color: Colors.transparent),
                                      key: ValueKey(
                                          '${item['video_id']}_$index'), // key绑定到包含Stack的Container上
                                      child: Stack(
                                        clipBehavior: Clip.none, // 允许子组件超出边界显示
                                        children: [
                                          ClipRRect(
                                            borderRadius:
                                                BorderRadius.circular(8),
                                            child: Container(
                                              width: 56.h,
                                              height: 75.h,
                                              child: isLocal
                                                  ? Image.file(File(imageUrl),
                                                      fit: BoxFit.fill)
                                                  : Image.network(imageUrl,
                                                      fit: BoxFit.cover),
                                            ),
                                          ),
                                          Padding(
                                            padding: EdgeInsets.only(
                                                left: 4.w, top: 4.h),
                                            child: Container(
                                              width: 14.w,
                                              height: 14.h,
                                              decoration: BoxDecoration(
                                                borderRadius:
                                                    BorderRadius.circular(4.r),
                                                color: Color.fromRGBO(
                                                    255, 255, 255, 0.75),
                                              ),
                                              child: Center(
                                                child: Text(
                                                    (index + 1).toString(),
                                                    style: TextStyle(
                                                        color:
                                                            Color(0xFF333333),
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        fontSize: 9.sp)),
                                              ),
                                            ),
                                          ),
                                          Positioned(
                                            right: -11.w,
                                            top: -11.h,
                                            child: InkWell(
                                                onTap: () =>
                                                    deleteMaterial(item),
                                                child: Padding(
                                                  padding: EdgeInsets.all(8.w),
                                                  child: Container(
                                                    width: 16.w,
                                                    height: 16.h,
                                                    decoration: BoxDecoration(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              16.r),
                                                      color: Color.fromRGBO(
                                                          0, 0, 0, 0.65),
                                                    ),
                                                    child: Center(
                                                      child: Container(
                                                        width: 8.w,
                                                        height: 2.h,
                                                        decoration:
                                                            BoxDecoration(
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(
                                                                      4.r),
                                                          color: Colors.white,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                )),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          height: 1.h,
                          color: Color(0xFFF7F8FA),
                        ),
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Padding(
                              padding: EdgeInsets.only(
                                  left: 12.w,
                                  right: 12.w,
                                  top: 8.h,
                                  bottom: 8.h),
                              child: InkWell(
                                onTap: () async {
                                  TrackEvent.report('OriginalMaterial', 'Click', 'GenerateVideo', { 'video_id': selectedItems }, '{}');
                                  MaterialSelectDialog.onOk?.call(selectedItems, audioVideoDuration);
                                  Navigator.of(context).pop();
                                },
                                child: Container(
                                  height: 40.h,
                                  decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(40.r),
                                      color: Color(0xFF1C1C1E)),
                                  child: Center(
                                    child: Text(widget.submitButtonText,
                                        style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 14.sp,
                                            fontWeight: FontWeight.w500)),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        )
                      ],
                    ))
              ],
            )));
  }
}
