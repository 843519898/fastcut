import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../utils/native_bridge.dart';
import '../../utils/storage_util.dart';
import '../../config/app_env.dart';
import '../../routes/route_name.dart';
import '../../utils/tool/resolve_cdn.dart';
import '../../utils/tool/token_manager.dart';
import 'package:fluwx/fluwx.dart' as fluwx;
import 'package:flutter_module/components/share/share_manager.dart';
import 'package:provider/provider.dart';
import '../../provider/user_provider.dart';

// 样式常量
class _AppColors {
  static const Color background = Color(0xFFF6F6F6);
  static const Color cardBackground = Colors.white;
  static const Color toolItemBackground = Color(0xFFF7F8FA);
  static const Color primaryText = Color(0xFF111111);
  static const Color secondaryText = Color(0xFF86909C);
  static const Color categoryText = Color(0xFF4E5969);
  static const Color navText = Color(0xFF333333);
}

class _AppSizes {
  static const double cardRadius = 12.0;
  static const double toolIconWidth = 35.0;
  static const double toolIconHeight = 40.0;
  static const double navBarHeight = 44.0;
}

// 工具数据配置
class _ToolConfig {
  static const Map<String, Map<String, String>> toolData = {
    '0': {
      'icon': '@cdn?79a5bf122aff',
      'text': '文案提取',
      'description': '高效内容提取',
      'type': 'h5',
      'path': '/kj/text-extract',
    },
    '1': {
      'icon': '@cdn?a70362c02ed6',
      'text': '审词大师',
      'description': '精准语句审核',
      'type': 'miniprogram',
      'miniID': 'gh_2f85b36640b6',
      'path': 'package-tools/wordReview/index',
    },
    '3': {
      'icon': '@cdn?76cc76bba610',
      'text': 'AI文案生成',
      'description': '智能创意文案',
      'type': 'h5',
      'path': '/kj/text-generate',
    },
    '4': {
      'icon': '@cdn?76f1e26a2654',
      'text': '去水印',
      'description': '免费无广',
      'type': 'h5',
      'path': '/kj/remove-watermark',
    },
    '8': {
      'icon': '@cdn?d7fd339f04d0',
      'text': '账号估值',
      'description': '专业评估',
      'type': 'miniprogram',
      'miniID': 'gh_31dc613661b0',
      'path': 'pagesB/valuation/index',
    },
    '9': {
      'icon': '@cdn?040e6fcc17d9',
      'text': '盯对标',
      'description': '了解竞对数据',
      'type': 'miniprogram',
      'miniID': 'gh_31dc613661b0',
      'path': 'pagesB/ding/index',
    },
    '14': {
      'icon': '@cdn?4a5c9f42632e',
      'text': '违规检测',
      'description': '视频更合规',
      'type': 'miniprogram',
      'miniID': 'gh_31dc613661b0',
      'path': 'pages_video_tools/duplication_detection/index',
    },
  };

  static final List<ToolCategory> categories = [
    ToolCategory(title: '文案工具', toolIds: ['3', '0', '1']),
    ToolCategory(title: '视频工具', toolIds: ['4', '14']),
    ToolCategory(title: '账号工具', toolIds: ['9', '8']),
  ];
}

class ToolboxPage extends StatefulWidget {
  final bool hasBack;

  const ToolboxPage({super.key, this.hasBack = false});

  @override
  State<ToolboxPage> createState() => _ToolboxPageState();
}

class _ToolboxPageState extends State<ToolboxPage> with AutomaticKeepAliveClientMixin {
  final fluwx.Fluwx _fluwx = fluwx.Fluwx();

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    super.dispose();
  }

  // 构建工具项映射
  Map<String, ToolItem> get _toolMap {
    return _ToolConfig.toolData.map((id, data) {
      return MapEntry(
        id,
        ToolItem(
          id: id,
          icon: resolveCDN(data['icon']!),
          text: data['text']!,
          description: data['description']!,
          func: (context) =>
              _handleToolAction(context, data['type']!, data['path']!, data['miniID'].toString()),
        ),
      );
    });
  }

  // 统一处理工具动作
  Future<void> _handleToolAction(
    BuildContext context,
    String type,
    String path,
    String id,
  ) async {
    await TokenManager.loginAndWait(
      onLoginSuccess: () async {
        switch (type) {
          case 'h5':
            _navigateToH5Page(context, path);
            break;
          case 'miniprogram':
            _navigateToMiniProgram(context, path, id);
            break;
          case 'livecard':
            await _navigateToLiveCard(context);
            break;
        }
      },
      onLoginFailed: () async {
        print('登录失败，无法使用工具');
      },
    );
  }

  // H5页面跳转
  void _navigateToH5Page(BuildContext context, String path) {
    Navigator.pushNamed(
      context,
      RouteName.h5RoutePage,
      arguments: {'url': '${AppEnv.h5BaseUrl}/h5$path'},
    );
  }

  // 小程序跳转
  void _navigateToMiniProgram(BuildContext context, String url, String id) {
    _launchWeChatMiniProgram(url, id);
    // NativeBridge.navigateToNativePage(url);
  }

  /// 跳转到微信小程序
  Future<void> _launchWeChatMiniProgram(path, id) async {
    try {
      print('📄 目标页面: $path');

      // 检查微信是否已安装
      bool wechatInstalled = await ShareManager.checkWeChatInstalled();
      if (!wechatInstalled) {
        print('❌ 微信未安装，无法跳转小程序');
        return;
      }

      // 获取用户token
      String? token;
      final userProvider = Provider.of<UserProvider>(context, listen: false);
      if (userProvider.isLoggedIn && userProvider.userInfo['token'] != null) {
        token = userProvider.userInfo['token'];
        print('🔑 获取到用户token: $token');
      } else {
        print('⚠️ 用户未登录或token为空，将不带token跳转');
      }

      // 构建带token的完整路径
      String fullPath = path;
      if (token != null && token.isNotEmpty) {
        // 检查路径是否已经包含参数
        String separator = path.contains('?') ? '&' : '?';
        fullPath = '${path}${separator}cx_token=${Uri.encodeComponent(token)}';
      }

      // 跳转到微信小程序 - 使用正确的fluwx API
      print('🚀 开始跳转微信小程序');
      print('📄 完整页面路径: $fullPath');

      try {
        // 按照官方demo: fluwx.open(target: MiniProgram(username: 'gh_xxx'))
        print('🚀 正在发送小程序跳转请求...');

        await _fluwx.open(
          target: fluwx.MiniProgram(
            username: id,
            path: fullPath,
            // miniProgramType: WXMiniProgramType.preview,
          ),
        );

        print('📤 小程序跳转请求已发送，等待响应...');
      } catch (e) {
        print('❌ 调用API异常: $e');
      }
    } catch (e) {
      print('❌ 跳转微信小程序异常: $e');
    }
  }

  // 直播手卡跳转
  Future<void> _navigateToLiveCard(BuildContext context) async {
    final Map userInfo = await StorageUtil.getUserInfo();
    final token = userInfo['token'] ?? '';
    final userId = userInfo['id'] ?? '';
    final url =
        'kjapp://wxmini?path=pages/index/index?id=gh_2bbbb1777489&cx_token=$token&user_id=$userId';
    await NativeBridge.navigateToNativePage(url);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          image: DecorationImage(
            image: NetworkImage(resolveCDN('@cdn?18dfb8cd6214')),
            fit: BoxFit.fitWidth,
            alignment: Alignment.topCenter,
          ),
          color: _AppColors.background,
        ),
        child: SafeArea(
          child: Column(
            children: [
              if (widget.hasBack) _buildNavigationBar(),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!widget.hasBack) _buildPageTitle(),
                      ..._buildToolCategories(),
                      SizedBox(height: 12.h),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // 构建页面标题
  Widget _buildPageTitle() {
    return Padding(
      padding: EdgeInsets.fromLTRB(15.w, 12.h, 15.w, 12.h),
      child: Text(
        '工具列表',
        style: TextStyle(
          fontSize: 20.sp,
          fontWeight: FontWeight.w600,
          color: Colors.black,
        ),
      ),
    );
  }

  // 构建工具分类列表
  List<Widget> _buildToolCategories() {
    return _ToolConfig.categories
        .map((category) => _buildToolCategory(category))
        .toList();
  }

  // 构建导航栏
  Widget _buildNavigationBar() {
    return Container(
      height: _AppSizes.navBarHeight.h,
      padding: EdgeInsets.symmetric(horizontal: 12.w),
      child: Row(
        children: [
          _buildBackButton(),
          Expanded(
            child: Center(
              child: Text(
                '工具列表',
                style: TextStyle(
                  fontSize: 18.sp,
                  fontWeight: FontWeight.w600,
                  color: _AppColors.navText,
                ),
              ),
            ),
          ),
          SizedBox(width: 34.w),
        ],
      ),
    );
  }

  // 构建返回按钮
  Widget _buildBackButton() {
    return GestureDetector(
      onTap: () => Navigator.pop(context),
      child: Container(
        padding: EdgeInsets.all(12.w),
        child: Icon(
          Icons.arrow_back_ios,
          size: 18.h,
          color: _AppColors.navText,
        ),
      ),
    );
  }

  // 构建工具分类
  Widget _buildToolCategory(ToolCategory category) {
    return Container(
      margin: EdgeInsets.only(bottom: 12.h, left: 12.w, right: 12.w),
      decoration: BoxDecoration(
        color: _AppColors.cardBackground,
        borderRadius: BorderRadius.circular(_AppSizes.cardRadius.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildCategoryTitle(category.title),
          _buildToolGrid(category.toolIds),
        ],
      ),
    );
  }

  // 构建分类标题
  Widget _buildCategoryTitle(String title) {
    return Padding(
      padding: EdgeInsets.only(left: 12.w, top: 12.h, bottom: 12.h),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 16.sp,
          fontWeight: FontWeight.w500,
          color: _AppColors.categoryText,
        ),
      ),
    );
  }

  // 构建工具网格
  Widget _buildToolGrid(List<String> toolIds) {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: 1.8,
      crossAxisSpacing: 12.w,
      mainAxisSpacing: 12.h,
      padding: EdgeInsets.only(left: 12.w, right: 12.w, bottom: 12.h),
      children: toolIds.map((toolId) {
        final tool = _toolMap[toolId];
        return tool != null ? _buildToolItem(tool) : const SizedBox.shrink();
      }).toList(),
    );
  }

  // 构建工具项
  Widget _buildToolItem(ToolItem tool) {
    return GestureDetector(
      onTap: () => tool.func(context),
      child: Container(
        padding: EdgeInsets.fromLTRB(12.w, 16.w, 12.w, 16.w),
        decoration: BoxDecoration(
          color: _AppColors.toolItemBackground,
          borderRadius: BorderRadius.circular(_AppSizes.cardRadius.r),
        ),
        child: Row(
          children: [
            Expanded(child: _buildToolInfo(tool)),
            SizedBox(width: 12.w),
            _buildToolIcon(tool.icon),
          ],
        ),
      ),
    );
  }

  // 构建工具信息
  Widget _buildToolInfo(ToolItem tool) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          tool.text,
          style: TextStyle(
            fontSize: 14.sp,
            fontWeight: FontWeight.w600,
            color: _AppColors.primaryText,
          ),
        ),
        SizedBox(height: 4.h),
        Text(
          tool.description,
          style: TextStyle(fontSize: 12.sp, color: _AppColors.secondaryText),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  // 构建工具图标
  Widget _buildToolIcon(String iconUrl) {
    return Image.network(
      iconUrl,
      width: _AppSizes.toolIconWidth.w,
      height: _AppSizes.toolIconHeight.h,
      fit: BoxFit.contain,
      errorBuilder: (context, error, stackTrace) => _buildErrorIcon(),
    );
  }

  // 构建错误图标
  Widget _buildErrorIcon() {
    return Container(
      width: _AppSizes.toolIconWidth.w,
      height: _AppSizes.toolIconHeight.h,
      decoration: BoxDecoration(
        color: Colors.grey[300],
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: Icon(Icons.apps, size: 24.w, color: Colors.grey[600]),
    );
  }
}

// 工具项数据模型
class ToolItem {
  final String id;
  final String icon;
  final String text;
  final String description;
  final Function(BuildContext) func;

  ToolItem({
    required this.id,
    required this.icon,
    required this.text,
    this.description = '',
    required this.func,
  });
}

// 工具分类数据模型
class ToolCategory {
  final String title;
  final List<String> toolIds;

  ToolCategory({required this.title, required this.toolIds});
}
