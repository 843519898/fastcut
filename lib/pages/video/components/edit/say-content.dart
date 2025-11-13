import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:characters/characters.dart'; // Added for characters package
import '../../../../utils/tool/resolve_cdn.dart';
import 'package:flutter_module/services/material.dart';
import 'package:flutter_module/pages/video/components/cost_bean_popup.dart';
import 'package:flutter_module/services/vip.dart';
import 'package:flutter_module/components/full_screen_loading.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:flutter_module/routes/route_name.dart';
import '../../../../utils/tool/sp_util.dart';
import '../../../../constants/cache_constants.dart';

class SayContent extends StatefulWidget {
  // 添加回调函数参数，用于获取素材数量
  final Function? onGetMaterialCount;
  // 添加文案字数变化回调函数
  final Function? onWordCountChanged;

  const SayContent({super.key, this.onGetMaterialCount, this.onWordCountChanged});

  @override
  State<SayContent> createState() => SayContentState();
}

class SayContentState extends State<SayContent> {
  // 文本控制器，用于获取和设置TextField内容
  final TextEditingController textController = TextEditingController();
  final TextEditingController douyinLinkController = TextEditingController();
  // 当前输入的字数
  int _currentLength = 0;
  // 素材数量
  int _materialCount = 0;
  // 素材总时长（秒）
  double _totalDuration = 0.0;
  // 建议文案字数
  int _suggestedWordCount = 0;
  Map<String, dynamic> chandouInfo = {'total': 0};
     bool isDisabled = true; // 控制按钮禁用状态

  @override
  void initState() {
    super.initState();
    // 监听文本变化，实时更新字数
    textController.addListener(() {
      setState(() {
        _currentLength = textController.text.characters.length;
      });
      // 文案字数变化时通知父组件
      if (widget.onWordCountChanged != null) {
        widget.onWordCountChanged!();
      }
    });

    _getChanDou();
    
    // 初始化时获取素材数量并计算建议字数
    _updateMaterialCount();
  }

  @override
  void dispose() {
    // 释放控制器资源，防止内存泄漏
    textController.dispose();
    douyinLinkController.dispose();
    super.dispose();
  }

  // 更新素材数量并计算建议字数
  void _updateMaterialCount() {
    try {
      // 通过回调函数获取素材数据
      if (widget.onGetMaterialCount != null) {
        final materialData = widget.onGetMaterialCount!();
        setState(() {
          _materialCount = materialData['count'] ?? 0;
          _totalDuration = materialData['totalDuration'] ?? 0.0;
          // 根据素材总时长计算建议字数：1秒约5个字
          _suggestedWordCount = _calculateSuggestedWordCount(_totalDuration);
        });
        print('素材数量: $_materialCount, 总时长: $_totalDuration秒, 建议字数: $_suggestedWordCount');
      }
    } catch (e) {
      print('获取素材数据失败: $e');
      // 如果获取失败，使用默认值
      setState(() {
        _materialCount = 0;
        _suggestedWordCount = 0;
      });
    }
  }

  // 根据素材总时长计算建议字数（1秒约5个字）
  int _calculateSuggestedWordCount(double totalDuration) {
    if (totalDuration <= 0) {
      return 0; // 默认建议字数
    } else {
      // 按照1秒5个字的比例计算，并四舍五入到10的倍数
      int suggestedWords = (totalDuration * 5).round();
      // 确保最小100字，最大500字
      suggestedWords = suggestedWords.clamp(0, 300);
      return suggestedWords;
    }
  }

  String getContent() {
    return textController.text;
  }

  // 手动更新素材数量的方法，供外部调用
  void updateMaterialCount() {
    _updateMaterialCount();
  }

  // 获取当前文案字数的方法，供外部调用
  int getCurrentWordCount() {
    return _currentLength;
  }

  Future<void> _getChanDou() async {
    try {
      final res = await getUserChanDou();

      // 检查返回数据结构
      if (res is Map<String, dynamic>) {
        // 如果有data字段，提取data内容
        final chandouData = res['data'] as Map<String, dynamic>? ?? res;
        chandouInfo = chandouData;
      } else {
        chandouInfo = {'total': 0};
      }
    } catch (e) {
      chandouInfo = {'total': 0};
    }
  }

  Future<void> getContentText(session_id) async {
    final res = await getGenerateTools({
      'session_id': session_id
    });
    res as Map;
    if (res['code'] == 0) {
      setState(() {
        textController.text = res['data']?['res'] ?? '';
      });
    } else {
      await Future.delayed(Duration(seconds: 1));
      await getContentText(session_id);
    }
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
                  Text('口播文案', style: TextStyle(color: Colors.black, fontSize: 16.sp, fontWeight: FontWeight.w500)),
                  InkWell(
                    onTap: () {
                      showGeneralDialog(
                        context: context,
                        barrierDismissible: true,
                        barrierLabel: '',
                        transitionDuration: Duration(milliseconds: 300),
                        pageBuilder: (context, animation, secondaryAnimation) {
                          bool _isDisabled = true; // 在对话框内部管理按钮状态
                          Map videoObj = {};

                          douyinLinkController.text = '';

                          getText() async {
                            final res = await getVideoText({
                              'aweme_id': videoObj['aweme_id'],
                              'aweme_type': videoObj['aweme_type'],
                            });
                            res as Map;
                            if (res['code'] != 0) {
                              FullScreenLoading.hide(context);
                              Fluttertoast.showToast(
                                msg: res['errMsg'],
                                toastLength: Toast.LENGTH_LONG,
                                gravity: ToastGravity.CENTER,
                              );
                              return;
                            }
                            if (res['data']['status'] == 'done') {
                              print(res['data']['text']);
                              FullScreenLoading.hide(context);
                              Fluttertoast.showToast(
                                msg: '提取成功',
                                toastLength: Toast.LENGTH_LONG,
                                gravity: ToastGravity.CENTER,
                              );
                              setState(() {
                                textController.text = res['data']['text'];
                              });
                              Navigator.of(context).pop();
                            } else {
                              await Future.delayed(Duration(seconds: 1));
                              await getText();
                            }
                          }
                          
                          return StatefulBuilder(
                            builder: (context, setState) {
                              return Center(
                                child: ScaleTransition(
                                  scale: CurvedAnimation(
                                    parent: animation,
                                    curve: Curves.easeOut,
                                  ),
                                  child: Container(
                                    width: 313,
                                    padding: EdgeInsets.only(left: 24.w, right: 24.w),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(16.r)
                                    ),
                                    child: IntrinsicHeight(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment: CrossAxisAlignment.center,
                                        children: [
                                          SizedBox(height: 24.h),
                                          Text('提取视频标题与口播文案', style: TextStyle(color: Colors.black, fontSize: 16.sp, fontWeight: FontWeight.w500, decoration: TextDecoration.none)),
                                          SizedBox(height: 8.h),
                                          Text('口播文案由语音识别生成，可能存在错别字，', style: TextStyle(color: Color(0xFF636366), fontSize: 12.sp, fontWeight: FontWeight.w400, decoration: TextDecoration.none)),
                                          SizedBox(height: 4.h),
                                          Row(
                                            mainAxisAlignment: MainAxisAlignment.start,
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text('请手动校对。', style: TextStyle(color: Color(0xFF636366), fontSize: 12.sp, fontWeight: FontWeight.w400, decoration: TextDecoration.none)),
                                              GestureDetector(
                                                onTap: () {
                                                  Navigator.pushNamed(
                                                    context,
                                                    RouteName.useTutorials,
                                                    arguments: { 'index': 2 },
                                                  );
                                                },
                                                child: Row(
                                                  children: [
                                                    Text('查看使用教程', style: TextStyle(color: Color(0xFF007AFF), fontSize: 12.sp, fontWeight: FontWeight.w400, decoration: TextDecoration.none)),
                                                    Icon(Icons.chevron_right, color: Color(0xFF007AFF), size: 18.sp,)
                                                  ],
                                                ),
                                              )
                                            ],
                                          ),
                                          SizedBox(height: 24.h),
                                          Container(
                                            width: double.infinity,
                                            padding: EdgeInsets.only(top: 8.h, bottom: 8.h, left: 12.w, right: 12.w),
                                            decoration: BoxDecoration(
                                                borderRadius: BorderRadius.circular(8.r),
                                                border: Border.all(
                                                    width: 1.w,
                                                    color: Color(0xFFE5E6EB)
                                                )
                                            ),
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                GestureDetector(
                                                  onTap: () async {
                                                    // 检查用户是否已经同意隐私政策
                                                    final sp = await SpUtil.getInstance();
                                                    final hasAgreedPrivacy = await sp.getData<bool>(CacheConstants.privacyAgreedKey, defValue: false);
                                                    
                                                    if (!hasAgreedPrivacy) {
                                                      Fluttertoast.showToast(
                                                        msg: '请先同意隐私政策',
                                                        toastLength: Toast.LENGTH_SHORT,
                                                        gravity: ToastGravity.CENTER,
                                                      );
                                                      return;
                                                    }

                                                    final clipboardData = await Clipboard.getData(Clipboard.kTextPlain);
                                                    if (clipboardData?.text != null) {
                                                      setState(() {
                                                        douyinLinkController.text = clipboardData!.text!;
                                                        _isDisabled = clipboardData.text!.trim().isEmpty;
                                                      });
                                                    }
                                                  },
                                                  child: Container(
                                                    width: 76.w,
                                                    height: 20.h,
                                                    decoration: BoxDecoration(
                                                        borderRadius: BorderRadius.circular(50.r),
                                                        color: Color(0xFFF6F6F6)
                                                    ),
                                                    child: Row(
                                                      mainAxisAlignment: MainAxisAlignment.center,
                                                      children: [
                                                        Image.network(resolveCDN('@cdn?b4b2bc4db78e'), width: 12.w, height: 12.h),
                                                        SizedBox(width: 4.w),
                                                        Text('粘贴链接', style: TextStyle(color: Color(0xFF636366), fontSize: 11.sp, fontWeight: FontWeight.w400, decoration: TextDecoration.none))
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                                SizedBox(height: 8.h),
                                                Material(
                                                  color: Colors.transparent,
                                                  child: Container(
                                                    height: 60.h,
                                                    decoration: BoxDecoration(
                                                      color: Colors.white,
                                                      borderRadius: BorderRadius.circular(8),
                                                    ),
                                                    child: TextField(
                                                      controller: douyinLinkController,
                                                      maxLines: null,
                                                      expands: true,
                                                      style: TextStyle(
                                                        fontSize: 14.sp,
                                                        color: Color(0xFF1D2129),
                                                      ),
                                                      decoration: InputDecoration(
                                                        isDense: true,
                                                        contentPadding: EdgeInsets.zero,
                                                        hintText: '请粘贴抖音短视频的分享链接',
                                                        hintStyle: TextStyle(
                                                          color: Color(0xFF86909C),
                                                          fontSize: 14.sp,
                                                        ),
                                                        border: InputBorder.none,
                                                        enabledBorder: InputBorder.none,
                                                        focusedBorder: InputBorder.none,
                                                      ),
                                                      onChanged: (value) {
                                                        setState(() {
                                                          // 当输入框有内容时启用按钮，否则禁用
                                                          _isDisabled = value.trim().isEmpty;
                                                        });
                                                      },
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          SizedBox(height: 24.h),
                                          SizedBox(
                                            width: double.infinity,
                                            child: ElevatedButton(
                                              onPressed: _isDisabled ? null : () async {
                                                FullScreenLoading.show(context, text: '提取中...');
                                                final res = await getUnLockVideoText({
                                                  'url': douyinLinkController.text,
                                                });
                                                res as Map;
                                                if (res['code'] != 0) {
                                                  FullScreenLoading.hide(context);
                                                  Fluttertoast.showToast(
                                                    msg: res['errMsg'],
                                                    toastLength: Toast.LENGTH_LONG,
                                                    gravity: ToastGravity.CENTER,
                                                  );
                                                  return;
                                                }
                                                videoObj = res['data'];
                                                await getText();
                                              },
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: _isDisabled ? Color.fromRGBO(120, 120, 128, 0.2) : Color(0xFF1C1C1E),
                                                elevation: 0,
                                                shadowColor: Colors.transparent,
                                                shape: RoundedRectangleBorder(
                                                  borderRadius: BorderRadius.circular(50),
                                                ),
                                                padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                                              ),
                                              child: Text(
                                                '提取文案',
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 14.sp,
                                                  fontWeight: FontWeight.w400,
                                                ),
                                              ),
                                            ),
                                          ),
                                          SizedBox(height: 4.h,),
                                          GestureDetector(
                                            onTap: () {
                                              Navigator.of(context).pop();
                                            },
                                            child: Container(
                                              width: double.infinity,
                                              height: 38.h,
                                              color: Colors.transparent,
                                              child: Center(
                                                child: Text('取消', style: TextStyle(
                                                  color: Color(0xFF8E8E93),
                                                  fontSize: 14.sp,
                                                  fontWeight: FontWeight.w500,
                                                  decoration: TextDecoration.none
                                                ),),
                                              ),
                                            ),
                                          ),
                                          SizedBox(height: 24.h),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      );
                    },
                    child: Container(
                      height: 24.h,
                      decoration: BoxDecoration(
                        color: Color(0xFFF2F3F5),
                        borderRadius: BorderRadius.circular(8)
                      ),
                      child: Center(
                        child: Padding(padding: EdgeInsets.only(left: 12.w, right: 12.w),
                        child: Text('提取文案', style: TextStyle(color: Color(0xFF4E5969), fontSize: 12.sp, fontWeight: FontWeight.w500))
                        ),
                      ),
                    ),
                  ),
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
                  padding: EdgeInsets.only(left: 12.w, right: 12.w, top: 8.h, bottom: 8.h),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 动态显示建议文案字数，根据素材总时长计算
                      Text(
                        _materialCount > 0 
                          ? '根据同款视频时长，建议文案字数约${_suggestedWordCount}字'
                          : '请输入口播文案',
                        style: TextStyle(color: Color(0xFF999999), fontSize: 12.sp)
                      ),
                      // 用SizedBox包裹TextField，设置高度为88.h，并去除下划线样式
                      TextField(
                          controller: textController, // 控制文本内容
                          maxLength: 300, // 限制最大输入字数为300
                          minLines: 3, // 最小显示3行
                          maxLines: null, // 允许多行，自动扩展
                          textAlignVertical: TextAlignVertical.top, // 文本从顶部开始
                          style: TextStyle(
                            color: Color(0xFF1D2129), // 设置文本颜色为#1D2129
                            fontSize: 14.sp, // 设置字体大小为14.sp
                          ), // 设置输入文本样式
                          decoration: InputDecoration(
                            hintText: '',
                            counterText: '', // 不使用默认的计数器，改为自定义
                            border: InputBorder.none, // 去掉下划线
                            enabledBorder: InputBorder.none, // 去掉下划线
                            focusedBorder: InputBorder.none, // 去掉下划线
                          ),
                          onChanged: (text) {
                            // 限制输入内容不超过300字
                            if (text.characters.length > 300) {
                              textController.text = text.characters.take(300).toString();
                              textController.selection = TextSelection.fromPosition(
                                TextPosition(offset: 300),
                              );
                            }
                            setState(() {
                              _currentLength = textController.text.characters.length;
                            });
                          },
                          onSubmitted: (text) {
                            // 只输出纯文本内容，去除颜色控制字符，方便调试
                            print('提交内容: $text');
                          },
                        ),
                      // 显示字数统计
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          InkWell(
                            onTap: () async {
                              final result = await showCostBeanPopup(
                                context: context,
                                title: '确定进行AI润色?',
                                costDesc: 'AI润色将会消耗 1 蝉豆',
                                confirmText: '立即生成',
                                totalRestNum: chandouInfo['total'] ?? 0,
                                constBean: 1,
                                remainingDownloads: chandouInfo['total'] ?? 0,
                                benefitCode: 'DigitalPersonCut',
                                isSHowDownloads: false
                              );

                              if (result == true) {
                                FullScreenLoading.show(context, text: '正在修改口播文案');
                                final res = await chatForGenerateTools({
                                  'text': textController.text
                                });
                                res as Map;
                                await getContentText(res['data']);
                                FullScreenLoading.hide(context);
                              }
                            },
                            child: Row(
                              children: [
                                Image.network(resolveCDN('@cdn?1e66c6bca3a3'), width: 16.w, height: 16.h),
                                SizedBox(width: 4.w),
                                Text('AI润色', style: TextStyle(color: Color(0xFF22262C), fontSize: 12.sp, fontWeight: FontWeight.w500))
                              ],
                            ),
                          ),
                          Padding(
                            padding: EdgeInsets.only(top: 4.h, right: 2.w),
                            child: Text(
                              ' ${_currentLength}/300',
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