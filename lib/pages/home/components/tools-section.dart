import 'package:flutter/material.dart';
import 'package:flutter_module/utils/tool/resolve_cdn.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import '../../../../routes/route_name.dart';
import '../../../provider/user_provider.dart';
import '../../../utils/native_bridge.dart';
import '../../../config/app_env.dart';
import '../../../utils/storage_util.dart';
import 'package:flutter_module/utils/track_event.dart';

// ===== 数据模型 =====
class ToolItem {
  final String iconUrl;
  final String title;
  final VoidCallback onTap;

  const ToolItem({
    required this.iconUrl,
    required this.title,
    required this.onTap,
  });
}

// ===== 常量配置 =====
class _ToolsSectionConstants {
  // 滚动指示器配置
  static const double scrollIndicatorTrackWidth = 24.0;
  static const double scrollIndicatorWidth = 16.0;
  static const double scrollIndicatorHeight = 4.0;
  static const Color scrollIndicatorColor = Color(0xFF884AFF);
  static final Color scrollIndicatorTrackColor =
      Colors.grey[300] ?? Colors.grey;

  // 布局配置
  static const double toolItemWidth = 56.0;
  static const double toolItemHeight = 44.0;
  static const double toolItemIconSize = 20.0;
  static const double toolItemSpacing = 12.0;

  // 文本样式
  static final TextStyle toolTitleStyle = TextStyle(
    color: Colors.black,
    fontSize: 11,
  );

  // 图标URL
  static const String materialDownloadIconUrl = '@cdn?4b4eea32c7bd';
  static const String removeWatermarkIconUrl = '@cdn?c1230b439bd5';
  static const String textExtractionIconUrl = '@cdn?485e222e7d54';
  static const String aiWriterIconUrl = '@cdn?8a9116c5f00b';
  static const String toolboxIconUrl = '@cdn?f14f9d72ea54';
}

// ===== 滚动指示器逻辑混入 =====
mixin ScrollIndicatorMixin<T extends StatefulWidget> on State<T> {
  double scrollProgress = 0.0;
  bool showIndicator = false;

  void initializeScrollIndicator(ScrollController controller) {
    controller.addListener(() => updateScrollIndicator(controller));
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => checkIfScrollable(controller),
    );
  }

  void checkIfScrollable(ScrollController controller) {
    if (!mounted || !controller.hasClients) return;

    final maxScroll = controller.position.maxScrollExtent;
    final shouldShow = maxScroll > (0.0 + Tolerance.defaultTolerance.distance);

    if (shouldShow != showIndicator) {
      if (mounted) {
        setState(() {
          showIndicator = shouldShow;
          if (shouldShow) {
            calculateAndUpdateProgress(controller);
          }
        });
      }
    }
  }

  void updateScrollIndicator(ScrollController controller) {
    calculateAndUpdateProgress(controller);
  }

  void calculateAndUpdateProgress(ScrollController controller) {
    if (!mounted || !controller.hasClients) return;

    final maxScroll = controller.position.maxScrollExtent;
    final currentScroll = controller.offset;
    final shouldShow = maxScroll > (0.0 + Tolerance.defaultTolerance.distance);

    final progress =
        shouldShow ? (currentScroll / maxScroll).clamp(0.0, 1.0) : 0.0;

    if (progress != scrollProgress || shouldShow != showIndicator) {
      if (mounted) {
        setState(() {
          scrollProgress = progress;
          showIndicator = shouldShow;
        });
      }
    }
  }

  Widget buildScrollIndicator() {
    if (!showIndicator) {
      return SizedBox(height: _ToolsSectionConstants.scrollIndicatorHeight.h);
    }

    const trackWidth = _ToolsSectionConstants.scrollIndicatorTrackWidth;
    const indicatorWidth = _ToolsSectionConstants.scrollIndicatorWidth;
    const indicatorHeight = _ToolsSectionConstants.scrollIndicatorHeight;
    const indicatorColor = _ToolsSectionConstants.scrollIndicatorColor;
    final trackColor = _ToolsSectionConstants.scrollIndicatorTrackColor;

    final maxIndicatorOffset = trackWidth - indicatorWidth;
    final currentIndicatorOffset = scrollProgress * maxIndicatorOffset;

    return Container(
      width: trackWidth.w,
      height: indicatorHeight.h,
      decoration: BoxDecoration(
        color: trackColor,
        borderRadius: BorderRadius.circular(10.0),
      ),
      child: Stack(
        children: [
          Positioned(
            left: currentIndicatorOffset.w,
            top: 0,
            bottom: 0,
            child: Container(
              width: indicatorWidth.w,
              decoration: BoxDecoration(
                color: indicatorColor,
                borderRadius: BorderRadius.circular(10.0),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ===== 认证逻辑辅助类 =====
class AuthenticationHelper {
  static Future<bool> checkUserAuthentication() async {
    final Map userInfo = await StorageUtil.getUserInfo();
    return userInfo.containsKey('token') && userInfo['token'] != '';
  }

  static Future<void> requireAuthentication(
    BuildContext context,
    VoidCallback onAuthenticated,
  ) async {
    final isAuthenticated = await checkUserAuthentication();
    if (isAuthenticated) {
      onAuthenticated();
    } else {
      NativeBridge.openUserLogin();
    }
  }
}

// ===== 工具栏组件 =====
class ToolsSection extends StatefulWidget {
  final Function() onReset;
  final Function(int)? onTabChange;

  const ToolsSection({
    Key? key,
    required this.onReset,
    this.onTabChange,
  }) : super(key: key);

  @override
  State<ToolsSection> createState() => _ToolsSectionState();
}

class _ToolsSectionState extends State<ToolsSection> with ScrollIndicatorMixin {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    initializeScrollIndicator(_scrollController);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  // ===== 数据配置 =====
  List<ToolItem> get _toolItems => [
        ToolItem(
          iconUrl: resolveCDN(_ToolsSectionConstants.materialDownloadIconUrl),
          title: '素材下载',
          onTap: _onMaterialDownload,
        ),
        ToolItem(
          iconUrl: resolveCDN(_ToolsSectionConstants.removeWatermarkIconUrl),
          title: '去水印',
          onTap: _onRemoveWatermark,
        ),
        ToolItem(
          iconUrl: resolveCDN(_ToolsSectionConstants.textExtractionIconUrl),
          title: '文案提取',
          onTap: _onTextExtraction,
        ),
        ToolItem(
          iconUrl: resolveCDN(_ToolsSectionConstants.aiWriterIconUrl),
          title: 'AI文案',
          onTap: _onAIWriter,
        ),
        ToolItem(
          iconUrl: resolveCDN(_ToolsSectionConstants.toolboxIconUrl),
          title: '工具箱',
          onTap: _onToolbox,
        ),
      ];

  @override
  Widget build(BuildContext context) {
    final userProvider = Provider.of<UserProvider>(context);
    
    // 如果 isRelease 为 false，则不显示任何内容
    if (!userProvider.isRelease) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 12.h),
      margin: EdgeInsets.only(bottom: 9.0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.0),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: _toolItems
              .map((tool) => Expanded(
                    child: _buildToolButton(tool),
                  ))
              .toList(),
        ),
      ),
    );
  }

  // ===== UI 构建方法 =====
  Widget _buildToolButton(ToolItem tool) {
    return GestureDetector(
      onTap: tool.onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 2.h),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Image.network(
                tool.iconUrl,
                width: _ToolsSectionConstants.toolItemIconSize.w,
                height: _ToolsSectionConstants.toolItemIconSize.h,
                fit: BoxFit.contain,
              ),
            ),
            SizedBox(height: 4.h),
            Flexible(
              child: Text(
                tool.title,
                style: _ToolsSectionConstants.toolTitleStyle.copyWith(
                  fontSize: 11.sp,
                ),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 素材下载
  void _onMaterialDownload() async {
    TrackEvent.report('Home', 'Click', 'MaterialDownload', '', '{}');
    await AuthenticationHelper.requireAuthentication(context, () {
      // 切换到素材页面 (假设素材页面是第1个tab，索引为1)
      widget.onTabChange?.call(1);
    });
  }

  void _onRemoveWatermark() async {
    TrackEvent.report('Home', 'Click', 'Removewatermark', '', '{}');
    await AuthenticationHelper.requireAuthentication(context, () {
      Navigator.pushNamed(
        context,
        RouteName.h5RoutePage,
        arguments: {'url': '${AppEnv.h5BaseUrl}/h5/kj/remove-watermark'},
      );
    });
  }

  void _onTextExtraction() async {
    TrackEvent.report('Home', 'Click', 'CopyExtraction', '', '{}');
    await AuthenticationHelper.requireAuthentication(context, () {
      Navigator.pushNamed(
        context,
        RouteName.h5RoutePage,
        arguments: {'url': '${AppEnv.h5BaseUrl}/h5/kj/text-extract'},
      );
    });
  }

  void _onAIWriter() async {
    TrackEvent.report('Home', 'Click', 'AIWriter', '', '{}');
    await AuthenticationHelper.requireAuthentication(context, () {
      Navigator.pushNamed(
        context,
        RouteName.h5RoutePage,
        arguments: {'url': '${AppEnv.h5BaseUrl}/h5/kj/text-generate'},
      );
    });
  }

  void _onToolbox() async {
    TrackEvent.report('Home', 'Click', 'ToolBox', '', '{}');
    // 切换到工具页面 (假设工具页面是第2个tab，索引为2)
    widget.onTabChange?.call(2);
  }
}
