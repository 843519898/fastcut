import 'package:flutter/material.dart';
import 'package:flutter_module/routes/route_name.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter/cupertino.dart';
import 'dart:convert';
import 'package:flutter_module/routes/routes_change.dart';
import 'package:flutter_module/pages/video/components/edit/top-material.dart';
import 'package:flutter_module/pages/video/components/edit/say-content.dart';
import 'package:flutter_module/pages/video/components/edit/font-content.dart';
import 'package:flutter_module/pages/video/components/edit/voice-content.dart';
import 'package:flutter_module/pages/video/components/edit/bgm-content.dart';
import 'package:flutter_module/pages/video/components/edit/title-content.dart';
import '../../services/goods.dart'; // 接口
import 'package:fluttertoast/fluttertoast.dart';
import '../../../pages/login/service/login_manager.dart';
import '../../../../provider/user_provider.dart';
import 'package:provider/provider.dart';

class Edit extends StatefulWidget {
  final dynamic params;

  const Edit({super.key, this.params});

  @override
  State<Edit> createState() => _EditState();
}

class _EditState extends State<Edit>
    with WidgetsBindingObserver, RouteChangeMixin {
  // 添加GlobalKey用于访问TopMaterial的状态
  final GlobalKey<TopMaterialState> topMaterialKey =
      GlobalKey<TopMaterialState>();
  final GlobalKey<SayContentState> sayContentKey = GlobalKey<SayContentState>();
  final GlobalKey<FontContentState> fontContentKey =
      GlobalKey<FontContentState>();
  final GlobalKey<VoiceContentState> voiceContentKey =
      GlobalKey<VoiceContentState>();
  final GlobalKey<BgmContentState> bgmContentKey = GlobalKey<BgmContentState>();
  final GlobalKey<TitleContentState> titleContentKey =
      GlobalKey<TitleContentState>();

  Map product = {};
  String digital_model_id = '';

  @override
  void initState() {
    super.initState();
    setState(() {
      digital_model_id = widget.params?['digital_model_id'] ?? ''; // 数字人id
    });
    if (widget.params?.containsKey('product_id') ?? false) {
      getGoodsApi();
    }
  }

  void getGoodsApi() async {
    final res = await getDetailInfo({'product_id': widget.params['product_id']});
    res as Map;
    product = res['data'];
    topMaterialKey.currentState?.openMaterialDialog(product['product_id_ori']);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () {
        FocusScope.of(context).unfocus();
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
            child: Column(
              children: [
                TopMaterial(
                  key: topMaterialKey, 
                  params: widget.params,
                  onMaterialCountChanged: () {
                    // 当素材数量变化时，通知SayContent组件更新
                    sayContentKey.currentState?.updateMaterialCount();
                  },
                  onGetWordCount: () {
                    // 获取SayContent组件的文案字数
                    return sayContentKey.currentState?.getCurrentWordCount() ?? 0;
                  },
                ),
                Expanded(
                    child: SingleChildScrollView(
                      child: Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: Color(0xFFF7F8FA),
                        ),
                        child: Padding(
                            padding: EdgeInsets.all(12),
                            child: Container(
                              decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12)),
                              child: Column(
                                children: [
                                  SayContent(
                                    key: sayContentKey,
                                    onGetMaterialCount: () {
                                      // 通过GlobalKey获取TopMaterial组件的素材数据
                                      final materials = topMaterialKey.currentState?.getSelectMaterial ?? [];
                                      int count = materials.length;
                                      
                                      // 计算总时长
                                      double totalDuration = 0.0;
                                      for (var material in materials) {
                                        final duration = material['video_duration'];
                                        if (duration != null) {
                                          if (duration is String) {
                                            totalDuration += double.tryParse(duration) ?? 0.0;
                                          } else if (duration is num) {
                                            totalDuration += duration.toDouble();
                                          }
                                        }
                                      }
                                      
                                      return {
                                        'count': count,
                                        'totalDuration': totalDuration,
                                      };
                                    },
                                    onWordCountChanged: () {
                                      // 当文案字数变化时，通知TopMaterial组件更新建议时长
                                      topMaterialKey.currentState?.updateSuggestedDuration();
                                    },
                                  ),
                                  SizedBox(height: 12.h),
                                  FontContent(key: fontContentKey, params: widget.params),
                                  SizedBox(height: 12.h),
                                  VoiceContent(key: voiceContentKey),
                                  SizedBox(height: 12.h),
                                  BgmContent(key: bgmContentKey),
                                  TitleContent(key: titleContentKey)
                                ],
                              ),
                            )),
                      ),
                    )),
                Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.white,
                  ),
                  child: Padding(
                    padding: EdgeInsets.all(10),
                    child: GestureDetector(
                      child: Container(
                        width: double.infinity,
                        height: 48.h,
                        decoration: BoxDecoration(
                          color: Color(0xFF22262C),
                          borderRadius: BorderRadius.circular(50.r),
                        ),
                        child: Center(
                            child: InkWell(
                              onTap: () async {
                                List material = topMaterialKey.currentState?.getSelectMaterial ?? [];
                                if (material.isEmpty && digital_model_id.isEmpty) {
                                  Fluttertoast.showToast(
                                    msg: '请先选择素材资源',
                                    toastLength: Toast.LENGTH_LONG,
                                    gravity: ToastGravity.CENTER,
                                  );
                                  return;
                                }

                                String sayContent = sayContentKey.currentState?.getContent() ?? '';

                                if (sayContent.isEmpty) {
                                  Fluttertoast.showToast(
                                    msg: '请输入口播文案后继续',
                                    toastLength: Toast.LENGTH_LONG,
                                    gravity: ToastGravity.CENTER,
                                  );
                                  return;
                                }

                                final editVideoParams = {
                                  'material': material,
                                  'isSoundOn':
                                  topMaterialKey.currentState?.isSoundOn ?? false,
                                  'sayContent': sayContent,
                                  'fontContent':
                                  fontContentKey.currentState?.getSelectItem(),
                                  'voiceContent':
                                  voiceContentKey.currentState?.getSelectItem(),
                                  'bgmContent':
                                  bgmContentKey.currentState?.getSelectItem(),
                                  'titleContent':
                                  titleContentKey.currentState?.getSelectItem(),
                                  'product': product ?? {},
                                  ...widget.params ?? {}
                                };

                                final userProvider = context.read<UserProvider>();
                                if (userProvider.isLoggedIn) {
                                  Navigator.pushNamed(context, RouteName.loading,
                                      arguments: {
                                        'editVideoParams': jsonEncode(editVideoParams),
                                      });
                                } else {
                                  LoginManager.startLogin(
                                    onComplete: (result) {
                                      if (result.success) {
                                      } else {
                                        // 登录失败处理
                                      }
                                    },
                                  );
                                }

                              },
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(50.r),
                                  gradient: LinearGradient(
                                    begin: Alignment.centerLeft,
                                    end: Alignment.centerRight,
                                    colors: [
                                      Color(0xFF4DA8FF),
                                      Color(0xFF884AFF),
                                    ],
                                  ),
                                ),
                                child: Center(
                                  child: Text('生成预览视频',
                                      style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 16.sp,
                                          fontWeight: FontWeight.w500)),
                                ),
                              ),
                            )),
                      ),
                    ),
                  ),
                )
              ],
            )),
      ),
    );
  }
}
