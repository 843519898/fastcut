import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../../provider/user_provider.dart';
import '../../utils/tool/token_manager.dart';
import '../../models/setting.m.dart';
import '../../services/common_service.dart';
import 'about_us_page.dart';
import '../../pages/login/service/wechat_login_service.dart';
import '../../routes/route_name.dart';
import '../../components/kj_colors/kj_colors.dart';
import '../../utils/umeng_manager.dart';
import 'package:flutter_module/components/update_app/update_app.dart';

class SettingPage extends StatefulWidget {
  const SettingPage({super.key, this.params});
  final dynamic params;

  @override
  State<SettingPage> createState() => _SettingPageState();
}

class _SettingPageState extends State<SettingPage> {
  final List<String> titles = [
    "头像",
    "昵称",
    "手机号更换",
    "微信绑定",
    "设置登录密码",
    "关于我们",
    "检查版本"
  ];
  bool isUpdate = false; // TODO: 从版本检查API获取
  String appVersion = '';
  SettingStatusModel? settingStatus;
  bool isLoadingStatus = true;
  Map appVersionMap = {};

  @override
  void initState() {
    super.initState();
    _loadAppVersion();
    _loadBindStatus();
    _getAppVersionApi();
  }

  void _getAppVersionApi() async {
    final res = await getAppVersion();
    res as Map;
    appVersionMap = res;
    if (res['data']['is_latest']) {
      return;
    }
    setState(() {
      isUpdate = true;
    });
  }

  Future<void> _loadBindStatus() async {
    try {
      final res = await bindStatus();
      print('绑定状态: $res');

      // 解析返回的数据
      final response = SettingApiResponse.fromJson(res as Map<String, dynamic>);
      if (response.isSuccess && response.data != null) {
        setState(() {
          settingStatus = response.data;
          isLoadingStatus = false;
        });
      } else {
        setState(() {
          isLoadingStatus = false;
        });
      }
    } catch (e) {
      setState(() {
        isLoadingStatus = false;
      });
    }
  }

  Future<void> _loadAppVersion() async {
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      setState(() {
        appVersion = 'v${packageInfo.version}';
      });
    } catch (e) {
      setState(() {
        appVersion = 'v2.0.0';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            CupertinoIcons.back,
            color: Colors.black,
            size: 24.sp,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          '设置',
          style: TextStyle(
            color: Colors.black,
            fontSize: 18.sp,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
      ),
      body: Consumer<UserProvider>(
        builder: (context, userProvider, child) {
          if (isLoadingStatus) {
            return Center(
              child: CircularProgressIndicator(),
            );
          }

          return SingleChildScrollView(
            child: Column(
              children: [
                // 设置列表
                Container(
                  margin: EdgeInsets.only(top: 20.h, left: 12.w, right: 12.w),
                  child: Column(
                    children: List.generate(titles.length, (index) {
                      return _buildSettingCell(context, index, userProvider);
                    }),
                  ),
                ),

                SizedBox(height: 80.h),
                Container(
                  margin: EdgeInsets.symmetric(horizontal: 12.w),
                  child: Material(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12.r),
                    child: InkWell(
                      onTap: _logout,
                      borderRadius: BorderRadius.circular(12.r),
                      child: Container(
                        height: 50.h,
                        width: double.infinity,
                        alignment: Alignment.center,
                        child: Text(
                          '退出登录',
                          style: TextStyle(
                            color: Colors.red,
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                SizedBox(height: 40.h),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildSettingCell(
      BuildContext context, int index, UserProvider userProvider) {
    final isFirst = index == 0;
    final isLast = index == titles.length - 1;

    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(isFirst ? 12.r : 0),
          bottom: Radius.circular(isLast ? 12.r : 0),
        ),
      ),
      child: InkWell(
        onTap: (index == 0 || index == 1)
            ? null
            : () => _handleCellTap(context, index), // 头像和昵称不可点击
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(isFirst ? 12.r : 0),
          bottom: Radius.circular(isLast ? 12.r : 0),
        ),
        child: Container(
          height: index == 0 ? 66.h : 50.h,
          padding: EdgeInsets.symmetric(horizontal: 16.w),
          decoration: BoxDecoration(
            border: index < titles.length - 1
                ? Border(
                    bottom: BorderSide(
                      color: Color(0x0F000000),
                      width: 1,
                    ),
                  )
                : null,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _getLeftTitle(index),
                  style: TextStyle(
                    color: Color(0xFF333333),
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              // 右侧内容
              if (_getRightContent(index, userProvider) != null)
                _getRightContent(index, userProvider)!,
              // 头像和昵称不显示箭头
              if (index != 0 && index != 1) ...[
                SizedBox(width: 8.w),
                // 右箭头或红点
                Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    Icon(
                      CupertinoIcons.chevron_forward,
                      size: 16.sp,
                      color: Color(0xFFCCCCCC),
                    ),
                    if (index == 6 && isUpdate) // 检查版本的红点
                      Positioned(
                        top: 4.h,
                        right: -8.w,
                        child: Container(
                          width: 8.w,
                          height: 8.h,
                          decoration: BoxDecoration(
                            color: Colors.red,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget? _getRightContent(int index, UserProvider userProvider) {
    switch (index) {
      case 0: // 头像 - 靠右边显示
        final avatar = userProvider.userInfo?['avatar'] ?? '';
        return Container(
          margin: EdgeInsets.only(right: 8.w), // 添加右边距让头像更靠右
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20.r),
            child: Image.network(
              avatar.isNotEmpty ? avatar : 'https://via.placeholder.com/40',
              width: 40.w,
              height: 40.h,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) {
                return Container(
                  width: 40.w,
                  height: 40.h,
                  decoration: BoxDecoration(
                    color: Color(0xFFF0F0F0),
                    borderRadius: BorderRadius.circular(20.r),
                  ),
                  child: Icon(
                    CupertinoIcons.person,
                    size: 20.sp,
                    color: Color(0xFF999999),
                  ),
                );
              },
            ),
          ),
        );
      case 1: // 昵称
        return Text(
          userProvider.userInfo['nickname'] ?? '',
          style: TextStyle(
            color: Color(0xFF999999),
            fontSize: 14.sp,
          ),
        );
      case 2: // 手机号
        return Text(
          _maskPhone(userProvider.userInfo['mobile'] ?? ''),
          style: TextStyle(
            color: Color(0xFF999999),
            fontSize: 14.sp,
          ),
        );
      case 3: // 微信绑定
        final hasWechat = settingStatus?.hasWechat ?? false;
        return Text(
          hasWechat ? '换绑' : '',
          style: TextStyle(
            color: Color(0xFF999999),
            fontSize: 14.sp,
          ),
        );
      case 6: // 版本
        return Text(
          appVersion.isNotEmpty ? appVersion : 'v2.0.0',
          style: TextStyle(
            color: Color(0xFF999999),
            fontSize: 14.sp,
          ),
        );
      default:
        return null;
    }
  }

  String _getLeftTitle(int index) {
    switch (index) {
      case 2:
        return '更换手机号';
      case 4:
        final hasPassword = settingStatus?.hasPassword ?? false;
        return hasPassword ? '修改密码' : '设置登录密码';
      default:
        return titles[index];
    }
  }

  void _handleCellTap(BuildContext context, int index) {
    switch (index) {
      case 1: // 昵称
        _showComingSoon('修改昵称');
        break;
      case 2: // 手机号更换
        _handlePhoneChange();
        break;
      case 3: // 微信绑定
        _handleWechatBinding();
        break;
      case 4: // 设置登录密码
        _handlePasswordSetting();
        break;
      case 5: // 关于我们
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const AboutUsPage()),
        );
        break;
      case 6: // 检查版本
        _handleVersionCheck();
        break;
    }
  }

  void _handlePhoneChange() async {
    final userProvider = Provider.of<UserProvider>(context, listen: false);
    final phone = userProvider.userInfo?['mobile'] ?? '';

    if (phone.isEmpty) {
      _showMessage('未绑定手机');
      return;
    }

    // 显示 iOS 风格的确认弹窗
    final shouldProceed = await _showPhoneChangeConfirmDialog();
    if (shouldProceed == true) {
      // 确认后才跳转到旧手机号验证页面
      Navigator.pushNamed(context, RouteName.oldPhoneVerifyCode);
    }
  }

  String _maskPhone(String phone) {
    if (phone.length == 11) {
      return '${phone.substring(0, 3)}****${phone.substring(7)}';
    }
    return phone;
  }

  void _handleWechatBinding() async {
    try {
      final wechatService = WechatLoginService();
      await wechatService.initWechatSdk();
      await wechatService.login();
    } catch (e) {
      print('微信登录异常: $e');
    }
  }

  void _handlePasswordSetting() async {
    // 显示 iOS 风格的确认弹窗
    final shouldProceed = await _showPasswordChangeConfirmDialog();
    if (shouldProceed == true) {
      // 确认后才跳转到忘记密码页面
      Navigator.pushNamed(context, RouteName.forgotPassword);
    }
  }

  void _handleVersionCheck() {
    if (isUpdate) {
      // _showComingSoon('版本更新');

      showGeneralDialog(
        // ignore: use_build_context_synchronously
        context: context,
        barrierDismissible: false, // 是否点击其他区域消失
        barrierLabel: "",
        barrierColor: Colors.black54, // 遮罩层背景色
        transitionDuration: const Duration(milliseconds: 150), // 弹出的过渡时长
        transitionBuilder: (
            BuildContext context,
            Animation<double> animation,
            Animation<double> secondaryAnimation,
            Widget child,
            ) {
          // 显示的动画组件
          return ScaleTransition(
            scale: Tween<double>(begin: 0, end: 1).animate(animation),
            child: child,
          );
        },
        pageBuilder: (context, animation, secondaryAnimation) {
          return Dialog(
            backgroundColor: Colors.transparent, // 背景颜色
            child: UpdateAppVersion(
                version: appVersionMap['data']['latest_version'], // 版本号
                info: appVersionMap['data']['latest_version_info']['desc'], // 更新内容介绍
                // ios是苹果应用商店地址
                iosUrl: appVersionMap['data']['latest_version_info']['url'],
                androidUrl: appVersionMap['data']['latest_version_info']['url'],
                force: appVersionMap['data']['latest_version_info']['force'] ?? false
            ),
          );
        },
      ).then((v) async {
        print('关闭弹窗');
      });
    } else {
      _showMessage('已经是最新版本');
    }
  }

  /// 退出登录 - 从mine页面复制过来的方法
  void _logout() async {
    // 显示确认对话框
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text('退出登录'),
          content: Text('确定要退出登录吗？'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text('取消'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(
                '确定',
                style: TextStyle(color: Colors.red),
              ),
            ),
          ],
        );
      },
    );

    if (shouldLogout == true) {
      try {
        // 获取设备token，添加调试信息
        final deviceToken = UmengManager.instance.getLastDeviceToken();
        print('退出登录 - 设备Token: ${deviceToken ?? "null"}');
        
        await logout({
          'device_token': deviceToken,
        });
        // 清除TokenManager中的数据
        await TokenManager.logout();

        // 清除UserProvider中的用户信息
        final userProvider = Provider.of<UserProvider>(context, listen: false);
        await userProvider.clearUserInfo();

        print('退出登录成功');
        Navigator.of(context)
            .popUntil((route) => route.settings.name == RouteName.appMain);
        // 可以显示成功提示
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('已退出登录'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );
      } catch (e) {
        print('退出登录失败: $e');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('退出登录失败，请重试'),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 2),
          ),
        );
      }
    }
  }

  void _showComingSoon(String feature) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$feature功能即将上线'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: Duration(seconds: 2),
      ),
    );
  }

  /// 显示密码修改确认弹窗
  Future<bool?> _showPasswordChangeConfirmDialog() async {
    final hasPassword = settingStatus?.hasPassword ?? false;
    final actionText = hasPassword ? '修改密码' : '设置登录密码';

    return showDialog<bool>(
      context: context,
      barrierDismissible: false, // 防止点击外部关闭
      builder: (BuildContext context) {
        return CupertinoAlertDialog(
          content: Padding(
            padding: EdgeInsets.symmetric(vertical: 8.h),
            child: Text(
              '您正在${actionText}，${actionText}后所有蝉妈妈矩阵产品都需使用新密码登录！\n蝉妈妈矩阵产品：蝉选、蝉妈妈、蝉魔方、蝉管家',
              style: TextStyle(
                fontSize: 16.sp,
                color: Color(0xFF333333),
                height: 1.4,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          actions: [
            CupertinoDialogAction(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(
                '取消',
                style: TextStyle(
                  fontSize: 16.sp,
                  color: Color(0xFF666666),
                ),
              ),
            ),
            CupertinoDialogAction(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(
                '确定',
                style: TextStyle(
                  fontSize: 16.sp,
                  color: KJColors.color_primary_1,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// 显示更换手机号确认弹窗
  Future<bool?> _showPhoneChangeConfirmDialog() async {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false, // 防止点击外部关闭
      builder: (BuildContext context) {
        return CupertinoAlertDialog(
          content: Padding(
            padding: EdgeInsets.symmetric(vertical: 8.h),
            child: Text(
              '您正在更改蝉妈妈矩阵产品的账号手机号，修改后所有蝉妈妈矩阵产品都需使用新手机号登录！\n蝉妈妈矩阵产品：蝉选、蝉妈妈、蝉魔方、蝉管家',
              style: TextStyle(
                fontSize: 16.sp,
                color: Color(0xFF333333),
                height: 1.4,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          actions: [
            CupertinoDialogAction(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(
                '取消',
                style: TextStyle(
                  fontSize: 16.sp,
                  color: Color(0xFF666666),
                ),
              ),
            ),
            CupertinoDialogAction(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(
                '确定',
                style: TextStyle(
                  fontSize: 16.sp,
                  color: KJColors.color_primary_1,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
