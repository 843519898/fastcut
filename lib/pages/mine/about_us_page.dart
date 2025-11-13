import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_module/utils/tool/resolve_cdn.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../../components/toolwebs/webview_page.dart';
import 'package:flutter_module/config/app_env.dart';
import 'package:flutter_module/pages/web_view/h5_route_page.dart';

class AboutUsPage extends StatefulWidget {
  const AboutUsPage({super.key});

  @override
  State<AboutUsPage> createState() => _AboutUsPageState();
}

class _AboutUsPageState extends State<AboutUsPage> {
  final List<String> titles = ["用户协议", "隐私政策", "注销账号"];
  String appVersion = '';

  @override
  void initState() {
    super.initState();
    _loadAppVersion();
  }

  Future<void> _loadAppVersion() async {
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      setState(() {
        appVersion = 'v${packageInfo.version}';
      });
    } catch (e) {
      print('获取版本信息失败: $e');
      setState(() {
        appVersion = 'v1.0.0';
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
          '关于我们',
          style: TextStyle(
            color: Colors.black,
            fontSize: 18.sp,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
      ),
      body: Stack(
        children: [
          Column(
            children: [
              // 头部区域
              _buildHeaderView(),
              // 列表区域
              Expanded(
                child: ListView.builder(
                  padding: EdgeInsets.only(top: 16.h),
                  itemCount: titles.length,
                  itemBuilder: (context, index) {
                    return _buildListCell(index);
                  },
                ),
              ),
            ],
          ),
          // 底部备案号
          Positioned(
            bottom: MediaQuery.of(context).padding.bottom + 10.h,
            left: 0,
            right: 0,
            child: Center(
              child: Text(
                '备案号：闽ICP备2021008123号-19A',
                style: TextStyle(
                  fontSize: 12.sp,
                  color: Color(0xFF999999),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderView() {
    return Container(
      width: double.infinity,
      height: 160.h,
      color: Colors.white,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(height: 40.h),
          // App Logo
          Image.asset('asset/images/login/logo.png', width: 60.w, height: 60.h),
          SizedBox(height: 12.h),
          // 版本信息
          Text(
            appVersion.isNotEmpty ? appVersion : 'v0.0.1',
            style: TextStyle(
              fontSize: 14.sp,
              color: Color(0xFF999999),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildListCell(int index) {
    final isFirst = index == 0;
    final isLast = index == titles.length - 1;

    return Container(
      margin: EdgeInsets.symmetric(horizontal: 12.w),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(isFirst ? 12.r : 0),
            bottom: Radius.circular(isLast ? 12.r : 0),
          ),
        ),
        child: InkWell(
          onTap: () => _handleCellTap(index),
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(isFirst ? 12.r : 0),
            bottom: Radius.circular(isLast ? 12.r : 0),
          ),
          child: Container(
            height: 50.h,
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
                    titles[index],
                    style: TextStyle(
                      color: Color(0xFF333333),
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                Icon(
                  CupertinoIcons.chevron_forward,
                  size: 16.sp,
                  color: Color(0xFFCCCCCC),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _handleCellTap(int index) {
    switch (index) {
      case 0: // 用户协议
        _openWebPage('用户协议', _getUserProtocolUrl());
        break;
      case 1: // 隐私政策
        _openWebPage('隐私政策', _getPrivacyPolicyUrl());
        break;
      case 2: // 注销账号
        _openWebPage('注销账号', _getCancellationUrl());
        break;
    }
  }

  void _openWebPage(String title, String url) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => H5RoutePage(
          url: url,
          title: title,
        ),
      ),
    );
  }

  String _getUserProtocolUrl() {
    // 使用normal_login_page.dart中的用户协议URL
    return '${AppEnv.h5BaseUrl}/h5/kj/user';
  }

  String _getPrivacyPolicyUrl() {
    // 使用normal_login_page.dart中的隐私政策URL
    return '${AppEnv.h5BaseUrl}/h5/kj/privacy';
  }

  String _getCancellationUrl() {
    // 注销账号的URL，可能需要根据实际情况调整
    return '${AppEnv.h5BaseUrl}/h5/kj/cancellation';
  }
}
