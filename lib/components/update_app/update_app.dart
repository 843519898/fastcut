import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ota_update/ota_update.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../utils/index.dart' show LogUtil;
import '../../utils/tool/perm_util.dart';
import '../../utils/tool/tips_util.dart';
export 'check_app_version.dart';

/// 更新APP组件
class UpdateAppVersion extends StatefulWidget {
  const UpdateAppVersion({
    this.info,
    this.filename,
    required this.version,
    required this.iosUrl,
    required this.androidUrl,
    required this.force
  });

  /// APP版本号
  final String version;

  /// 更新内容介绍
  final String? info;

  /// app下载后存储文件的名称
  final String? filename;

  /// IOS应用更新地址
  final String iosUrl;

  /// 安卓apk下载地址
  final String androidUrl;

  final bool force;

  @override
  State<UpdateAppVersion> createState() => _UpdateAppVersionState();
}

class _UpdateAppVersionState extends State<UpdateAppVersion> {
  final double widthWrap = 580.w;
  bool downloadFlag = false; // 是否正在下载
  double downAppProgress = 0;
  late String appVersion; // 最新版本号
  final String headerImg = 'asset/images/updateVersion/fire_rocket.png';

  @override
  void initState() {
    super.initState();
    appVersion = widget.version;
  }

  /// APP版本更新
  void _updateVersion() async {
    if (kIsWeb) return;
    if (Platform.isIOS) {
      Uri uri = Uri.parse(widget.iosUrl); // ios应用商店地址
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      } else {
        throw 'Could not launch ${uri.toString()}';
      }
    } else if (Platform.isAndroid) {
      // 安卓apk下载地址
      String url = widget.androidUrl;
      try {
        OtaUpdate()
            .execute(url, destinationFilename: widget.filename ?? 'flutter.apk')
            .listen(
          (OtaEvent event) {
            switch (event.status) {
              case OtaStatus.DOWNLOADING: // 下载中
                setState(() {
                  downAppProgress = double.parse(event.value!);
                });
                break;
              case OtaStatus.INSTALLING: //安装中
                setState(() {
                  downAppProgress = 100;
                });
                Navigator.pop(context);
                break;
              case OtaStatus.PERMISSION_NOT_GRANTED_ERROR: // 权限错误
                Tips.info('更新失败，请稍后再试');
                PermUtil.storagePerm(); // 权限申请
                break;
              default:
            }
          },
        );
      } catch (e) {
        LogUtil.d('更新失败，请稍后再试');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        print(widget.force);
        // 如果是强制更新，禁止返回
        if (widget.force) {
          return false;
        }
        return true;
      },
      child: Container(
        width: widthWrap,
        color: Colors.transparent,
        child: Column(
          mainAxisSize: MainAxisSize.min, // 自适应高度
          children: <Widget>[
          SizedBox(
            width: double.infinity,
            child: Stack(
              children: <Widget>[
                Container(
                    margin: const EdgeInsets.only(top: 63), // 减小顶部边距
                    child: Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16.r)
                      ),
                      child: Stack(
                        children: [
                          Positioned(
                            top: 0,
                            left: 0,
                            right: 0,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(16.r), // 设置圆角半径（例如12.0）
                              child: Image(
                                width: double.infinity,
                                height: 332.h,
                                image: AssetImage('asset/images/updateVersion/app_bg.png'),
                                fit: BoxFit.fill,
                              ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsets.only(left: 24.w, right: 24.w, top: 40.h, bottom: 24.h),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start, // 左对齐
                              children: <Widget>[
                                Image(
                                  height: 20.h,
                                  image: AssetImage('asset/images/updateVersion/version_text.png'),
                                  fit: BoxFit.fill,
                                ),
                                SizedBox(height: 4.h),
                                Container(
                                  margin: const EdgeInsets.only(left: 3, top: 4), // 减小间距
                                  child: Text(
                                    'v$appVersion', // 最新版本号
                                    style: TextStyle(
                                      fontSize: 12.sp,
                                      color: Color(0xFF8E8E93)
                                    ),
                                  ),
                                ),
                                SizedBox(height: 24.h),
                                Container(
                                  child: Text(widget.info.toString(), style: TextStyle(color: Color(0xFF636366), fontSize: 14.sp)),
                                ),
                                SizedBox(height: 24.h),
                                bottomW(),
                              ],
                            ),
                          )
                        ],
                      )
                    )
                ),
                Positioned(
                  top: 0.h,
                  right: -13.w,
                  child: Image(
                    width: 162.w,
                    height: 162.h,
                    image: AssetImage(headerImg),
                    fit: BoxFit.fill,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 24.h),
          if (!widget.force)
          InkWell(
            onTap: () {
              Navigator.of(context).pop();
            },
            child: Image(
              width: 24.w,
              height: 24.h,
              image: AssetImage('asset/images/updateVersion/close_circle.png'),
              fit: BoxFit.fill,
            ),
          )
        ],
      ),
    ));
  }

  /// 底部组件
  Widget bottomW() {
    Widget btnChild = upAppBtn();

    if (downloadFlag) {
      // 下载中，进度条
      btnChild = downProgressWidget();
    }

    return btnChild;
  }

  /// 进度条
  Widget downProgressWidget() {
    final double progWidth = 36.w;
    return Container(
      margin: const EdgeInsets.only(bottom: 5),
      width: 280.w,
      child: PhysicalModel(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(8), // 裁剪圆度
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          height: progWidth,
          child: Stack(
            children: <Widget>[
              SizedBox(
                height: progWidth,
                child: LinearProgressIndicator(
                  value: downAppProgress / 100, // 加载进度
                  valueColor: const AlwaysStoppedAnimation(Color(0xff009FF9)),
                  backgroundColor: Colors.black12,
                ),
              ),
              Container(
                alignment: Alignment.center,
                child: Text(
                  downAppProgress > 0 ? '下载进度:$downAppProgress%' : '准备下载中...',
                  style:
                      TextStyle(color: Colors.black, fontSize: 14.sp), // 减小字体大小
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 底部升级按钮
  Widget upAppBtn() {
    return SizedBox(
      width: double.infinity,
      height: 40.h,
      child: InkWell(
        onTap: () {
          _updateVersion(); // 版本检查及升级
          setState(() {
            downloadFlag = true;
          });
        },
        child: Stack(
          children: [
            Container(
              height: 40.h,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    Color(0xFF4DA8FF),
                    Color(0xFF884AFF),
                  ],
                ),
                border: Border.all(color: Colors.white, width: 1.w),
                borderRadius: BorderRadius.circular(40.r),
                boxShadow: [
                  BoxShadow(
                    color: Color(0x40362BD3), // 40 = 0.25 opacity
                    offset: Offset(0, 4),
                    blurRadius: 10,
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.white.withOpacity(0.32),
                        Colors.white.withOpacity(0),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(40.r),
                  ),
                  width: double.infinity,
                  height: double.infinity,
                  alignment: Alignment.center,
                  child: Text(
                    '立即升级',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 2,
                      fontSize: 14.sp,
                    ),
                  ),
              ),
            ),
            Positioned(
                top: 5.h,
                left: 10.w,
                right: 10.w,
                child: Container(
                  width: double.infinity,
                  height: 26.h,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(40.r),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.white.withOpacity(0.2),
                        Colors.white.withOpacity(0.0),
                      ],
                    ),
                  ),
                )
            ),
          ],
        )
       ),
    );
  }
}
