import 'package:flutter/material.dart';
import 'package:fluwx/fluwx.dart' as fluwx;
import 'share_types.dart';
import 'share_manager.dart';

class SharePopupView extends StatefulWidget {
  final List<ShareType> shareTypes;
  final ShareData shareData;
  final Function(ShareType)? onShareTap;

  const SharePopupView({
    super.key,
    required this.shareTypes,
    required this.shareData,
    this.onShareTap,
  });

  /// 显示分享弹窗
  static Future<void> show({
    required BuildContext context,
    required ShareData shareData,
    List<ShareType> shareTypes = const [
      ShareType.wxSession,
      ShareType.wxTimeline,
      ShareType.copyUrl,
      ShareType.systemShare,
    ],
    Function(ShareType)? onShareTap,
  }) async {
    return showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => SharePopupView(
        shareTypes: shareTypes,
        shareData: shareData,
        onShareTap: onShareTap,
      ),
    );
  }

  @override
  State<SharePopupView> createState() => _SharePopupViewState();
}

class _SharePopupViewState extends State<SharePopupView> {
  List<ShareType> availableShareTypes = [];
  final fluwx.Fluwx _fluwx = fluwx.Fluwx();
  late Function(fluwx.WeChatResponse) _responseListener;

  @override
  void initState() {
    super.initState();
    _checkAvailableShareTypes();
    _setupWeChatResponseListener();
  }

  @override
  void dispose() {
    _fluwx.removeSubscriber(_responseListener);
    super.dispose();
  }

  /// 设置微信响应监听器 - 按照官方demo
  void _setupWeChatResponseListener() {
    _responseListener = (response) {
      if (response is fluwx.WeChatLaunchMiniProgramResponse) {
        print('🎯 小程序跳转响应: isSuccessful=${response.isSuccessful}');
        if (response.isSuccessful) {
          print('✅ 成功跳转到微信小程序');
        } else {
          print('❌ 跳转微信小程序失败');
        }
      }
    };
    _fluwx.addSubscriber(_responseListener);
  }

  /// 检查可用的分享类型
  Future<void> _checkAvailableShareTypes() async {
    List<ShareType> available = [];

    for (ShareType type in widget.shareTypes) {
      if (type == ShareType.wxSession || type == ShareType.wxTimeline) {
        // 检查微信是否安装
        bool isWxInstalled = await ShareManager.checkWeChatInstalled();
        if (isWxInstalled) {
          available.add(type);
        }
      } else {
        available.add(type);
      }
    }

    setState(() {
      availableShareTypes = available;
    });
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;

    return Container(
      decoration: BoxDecoration(
        color: Color(0xFFF5F5F5),
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(25.0),
          topRight: Radius.circular(25.0),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 头部标题
          _buildHeader(),
          // 分享按钮网格
          _buildShareGrid(screenWidth),
          // 分割线
          Container(
            height: 1,
            color: Color(0xFFD1D1D1).withValues(alpha: 0.5),
          ),
          // 取消按钮
          _buildCancelButton(),
          // 底部安全区域
          SizedBox(height: MediaQuery.of(context).padding.bottom),
        ],
      ),
    );
  }

  /// 构建头部标题
  Widget _buildHeader() {
    return Container(
      height: 44.0,
      alignment: Alignment.center,
      child: Text(
        '分享给好友',
        style: TextStyle(
          fontSize: 16.0,
          fontWeight: FontWeight.w600,
          color: Color(0xFF333333),
        ),
      ),
    );
  }

  /// 构建分享按钮 - 水平排列样式
  Widget _buildShareGrid(double screenWidth) {
    const double itemWidth = 80.0;
    const double itemHeight = 100.0;
    const double margin = 10.0;

    return Container(
      width: screenWidth,
      padding: EdgeInsets.symmetric(horizontal: margin, vertical: 20.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: availableShareTypes.map((shareType) {
          return SizedBox(
            width: itemWidth,
            height: itemHeight,
            child: _buildShareButton(shareType, itemWidth),
          );
        }).toList(),
      ),
    );
  }

  /// 构建单个分享按钮 - 按照iOS设计
  Widget _buildShareButton(ShareType shareType, double itemWidth) {
    return GestureDetector(
      onTap: () => _onShareButtonTap(shareType),
      child: SizedBox(
        width: itemWidth,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // 图标 - 使用iOS尺寸和样式
            SizedBox(
              width: 50.0,
              height: 50.0,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12.0),
                child: _buildIcon(shareType),
              ),
            ),
            SizedBox(height: 8.0),
            // 标题 - 使用iOS字体样式
            Text(
              shareType.title,
              style: TextStyle(
                fontSize: 12.0,
                color: Color(0xFF666666),
                fontWeight: FontWeight.normal,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  /// 构建图标widget
  Widget _buildIcon(ShareType shareType) {
    final iconPath = shareType.iconPath;
    // PNG/JPG图标
    return Image.asset(
      iconPath,
      width: 24.0,
      height: 24.0,
    );
  }

  /// 构建取消按钮 - 扩大点击区域并添加小程序跳转
  Widget _buildCancelButton() {
    return GestureDetector(
      onTap: () async {
        print('取消按钮被点击 - 准备跳转微信小程序');
        Navigator.of(context).pop();
      },
      child: Container(
        width: double.infinity,
        height: 60.0, // 扩大高度增加点击区域
        padding: EdgeInsets.symmetric(vertical: 8.0), // 增加内边距
        alignment: Alignment.center,
        child: Container(
          width: double.infinity,
          height: 46.0,
          alignment: Alignment.center,
          child: Text(
            '取消',
            style: TextStyle(
              fontSize: 16.0,
              fontWeight: FontWeight.w500,
              color: Color(0xFF333333),
            ),
          ),
        ),
      ),
    );
  }

  /// 分享按钮点击事件
  void _onShareButtonTap(ShareType shareType) {
    Navigator.of(context).pop();

    // 调用分享管理器执行分享
    ShareManager.share(shareType, widget.shareData);

    // 回调给外部
    widget.onShareTap?.call(shareType);
  }

  // // 跳转到微信小程序
  // await _launchWeChatMiniProgram();

  // /// 跳转到微信小程序
  // Future<void> _launchWeChatMiniProgram() async {
  //   try {
  //     print('🚀 准备跳转微信小程序: gh_31dc613661b0');
  //     print('📄 目标页面: pages/index/index');

  //     // 检查微信是否已安装
  //     bool wechatInstalled = await ShareManager.checkWeChatInstalled();
  //     if (!wechatInstalled) {
  //       print('❌ 微信未安装，无法跳转小程序');
  //       return;
  //     }

  //     // 跳转到微信小程序 - 使用正确的fluwx API
  //     print('🚀 开始跳转微信小程序');
  //     print('🎯 目标小程序: gh_31dc613661b0');
  //     print('📄 目标页面: pages/index/index');
  //     // 使用官方demo的正确API调用方式
  //     try {
  //       // 按照官方demo: fluwx.open(target: MiniProgram(username: 'gh_xxx'))
  //       print('🚀 正在发送小程序跳转请求...');

  //       await _fluwx.open(
  //         target: fluwx.MiniProgram(
  //           username: 'gh_31dc613661b0',
  //           path: 'pages/index/index',
  //         ),
  //       );

  //       print('📤 小程序跳转请求已发送，等待响应...');
  //     } catch (e) {
  //       print('❌ 调用API异常: $e');
  //     }
  //   } catch (e) {
  //     print('❌ 跳转微信小程序异常: $e');
  //   }
  // }
}
