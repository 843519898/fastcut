import 'package:flutter/material.dart';
import 'package:flutter_module/components/toolwebs/webview_page.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'dart:async';
import 'package:url_launcher/url_launcher.dart';
import '../../../../utils/tool/resolve_cdn.dart';
import '../../../components/page_loding/page_loding.dart';
import '../../../routes/route_name.dart';

/// 头部背景轮播图组件
class HeaderBackgroundCarousel extends StatefulWidget {
  /// 轮播图片列表
  final List<String> images;

  /// 自动播放间隔时间（秒）
  final int autoPlayInterval;

  /// 轮播图高度
  final double height;

  /// 指示器位置
  final EdgeInsets indicatorPosition;

  const HeaderBackgroundCarousel({
    Key? key,
    this.images = const [
      '@cdn?d69ac5a4141d',
      '@cdn?71342c956852',
    ],
    this.autoPlayInterval = 5,
    this.height = 375,
    this.indicatorPosition = const EdgeInsets.only(right: 16, bottom: 170),
  }) : super(key: key);

  @override
  HeaderBackgroundCarouselState createState() =>
      HeaderBackgroundCarouselState();
}

class HeaderBackgroundCarouselState extends State<HeaderBackgroundCarousel>
    with SingleTickerProviderStateMixin {
  late PageController _pageController;
  Timer? _timer;
  int _currentIndex = 0;
  bool _isLoading = true;
  final Map<String, bool> _imageLoadStatus = {};

  // 无限循环相关
  static const int _infiniteMultiplier = 10000;
  late int _initialPage;

  @override
  void initState() {
    super.initState();
    // 计算初始页面位置，使其位于中间位置
    _initialPage = _infiniteMultiplier * widget.images.length;
    _pageController = PageController(
      viewportFraction: 1.0,
      initialPage: _initialPage,
    );
    _preloadImages();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  /// 预加载所有图片
  void _preloadImages() async {
    for (String imageUrl in widget.images) {
      _imageLoadStatus[imageUrl] = false;
    }

    List<Future<void>> loadFutures = widget.images.map((imageUrl) {
      return _preloadSingleImage(imageUrl);
    }).toList();

    try {
      await Future.wait(loadFutures);
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        _startAutoPlay();
      }
    } catch (e) {
      // 即使有图片加载失败，也显示轮播图
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        _startAutoPlay();
      }
    }
  }

  /// 预加载单张图片
  Future<void> _preloadSingleImage(String imageUrl) async {
    try {
      final String fullUrl = resolveCDN(imageUrl);
      final ImageProvider imageProvider = NetworkImage(fullUrl);
      final ImageStream stream =
          imageProvider.resolve(ImageConfiguration.empty);

      final Completer<void> completer = Completer<void>();
      late ImageStreamListener listener;

      listener = ImageStreamListener(
        (ImageInfo info, bool synchronousCall) {
          _imageLoadStatus[imageUrl] = true;
          stream.removeListener(listener);
          completer.complete();
        },
        onError: (dynamic exception, StackTrace? stackTrace) {
          _imageLoadStatus[imageUrl] = false;
          stream.removeListener(listener);
          completer.complete(); // 即使失败也完成，避免阻塞
        },
      );

      stream.addListener(listener);
      await completer.future;
    } catch (e) {
      _imageLoadStatus[imageUrl] = false;
    }
  }

  /// 开始自动播放
  void _startAutoPlay() {
    _timer =
        Timer.periodic(Duration(seconds: widget.autoPlayInterval), (timer) {
      if (_pageController.hasClients && mounted) {
        _nextPage();
      }
    });
  }

  /// 重置自动播放定时器
  void _resetAutoPlay() {
    _timer?.cancel(); // 取消当前定时器
    _startAutoPlay(); // 重新开始自动播放
  }

  /// 切换到下一页
  void _nextPage() {
    if (_pageController.hasClients) {
      final currentPage = _pageController.page?.round() ?? _initialPage;
      _pageController.animateToPage(
        currentPage + 1,
        duration: Duration(milliseconds: 500),
        curve: Curves.easeInOut,
      );
    }
  }

  /// 处理页面变化
  void _onPageChanged(int index) {
    if (mounted) {
      setState(() {
        _currentIndex = index % widget.images.length;
      });
      // 用户手动滑动后，重置自动播放定时器
      _resetAutoPlay();
    }
  }

  /// 处理轮播图点击事件
  void _onCarouselTap(int index) async {
    // 用户点击后，重置自动播放定时器
    _resetAutoPlay();

    try {
      switch (index) {
        case 0:
          Navigator.pushNamed(
            context,
            RouteName.useTutorials,
            arguments: { 'index': 0 },
          );
          break;
        case 1:
          // 第二张图片 - 跳转应用商城下载蝉选APP
          if (Theme.of(context).platform == TargetPlatform.iOS) {
            // iOS App Store - 使用外部浏览器打开
            final Uri uri = Uri.parse('https://itunes.apple.com/cn/app/id1659962021?mt=8');
            if (await canLaunchUrl(uri)) {
              await launchUrl(uri, mode: LaunchMode.externalApplication);
            }
          } else {
            // Android - 尝试打开应用市场搜索蝉选
            await _openAndroidAppStore();
          }
          break;
        default:
          return;
      }
    } catch (e) {
      // 处理错误，可以显示提示信息
      debugPrint('打开链接失败: $e');
    }
  }

  /// 打开Android应用市场蝉选APP详情页
  Future<void> _openAndroidAppStore() async {
    // 蝉选APP的包名 (需要替换为实际的包名)
    const String chanxuanPackageName = 'com.chanyu.chanxuan';

    // 定义各个应用市场的APP协议链接（只使用scheme协议，确保打开应用市场APP）
    final List<String> appStoreSchemes = [
      // Google Play Store - 直接打开应用市场APP
      'market://details?id=$chanxuanPackageName',

      // 华为应用市场 - 直接打开应用市场APP
      'appmarket://details?id=$chanxuanPackageName',

      // 荣耀应用市场 - 直接打开应用市场APP
      'honormarket://details?id=$chanxuanPackageName',

      // 小米应用商店 - 直接打开应用市场APP
      'mimarket://details?id=$chanxuanPackageName',

      // OPPO软件商店 - 直接打开应用市场APP
      'oppomarket://details?packageName=$chanxuanPackageName',

      // vivo应用商店 - 直接打开应用市场APP
      'vivomarket://details?id=$chanxuanPackageName',

      // 应用宝 - 直接打开应用市场APP
      'qqmarket://details?id=$chanxuanPackageName',

      // 360手机助手 - 直接打开应用市场APP
      '360market://details?id=$chanxuanPackageName',

      // 百度手机助手 - 直接打开应用市场APP
      'baidumarket://details?id=$chanxuanPackageName',
    ];

    bool opened = false;

    // 只尝试应用市场APP协议，不使用网页链接
    for (String scheme in appStoreSchemes) {
      try {
        final Uri uri = Uri.parse(scheme);
        if (await canLaunchUrl(uri)) {
          // 使用 platformDefault 模式，让系统决定最佳的打开方式
          // 这样可以避免Flutter应用被意外关闭
          await launchUrl(
            uri,
            mode: LaunchMode.platformDefault,
          );

          opened = true;
          debugPrint('成功打开应用市场: $scheme');

          // 添加短暂延迟，确保应用市场完全启动
          await Future.delayed(const Duration(milliseconds: 500));
          break;
        }
      } catch (e) {
        debugPrint('尝试打开应用市场失败: $scheme, 错误: $e');
        // 继续尝试下一个应用市场
        continue;
      }
    }

    // 如果所有应用市场都无法打开，则打开浏览器搜索
    if (!opened) {
      try {
        final Uri fallbackUri = Uri.parse('https://h5app.chanxuan.com/download');
        
        try {
          final bool launched = await launchUrl(
            fallbackUri,
            mode: LaunchMode.externalNonBrowserApplication,
          );
          if (launched) return;
        } catch (e) {
          debugPrint('尝试使用非浏览器应用打开失败: $e');
        }
        
        // 如果上面的方法失败，尝试使用 LaunchMode.externalApplication
        try {
          final bool launched = await launchUrl(
            fallbackUri,
            mode: LaunchMode.externalApplication,
          );
          if (launched) return;
        } catch (e) {
          debugPrint('尝试使用外部应用打开失败: $e');
        }
        
        // 最后尝试使用系统浏览器打开
        try {
          if (await canLaunchUrl(fallbackUri)) {
            final bool launched = await launchUrl(
              fallbackUri,
              mode: LaunchMode.platformDefault,
            );
            if (launched) return;
          }
        } catch (e) {
          debugPrint('尝试使用系统浏览器打开失败: $e');
        }
        
        debugPrint('所有打开链接的尝试都失败了');
      } catch (e) {
        debugPrint('打开链接时发生错误: $e');
      }
    }
  }

  /// 构建错误占位符
  Widget _buildErrorPlaceholder() {
    return Container(
      width: double.infinity,
      height: widget.height.h,
      color: Color(0xFFF5F5F5),
      child: Center(
        child: Icon(
          Icons.image_not_supported,
          size: 50.w,
          color: Color(0xFFCCCCCC),
        ),
      ),
    );
  }

  /// 构建加载指示器
  Widget _buildLoadingIndicator() {
    return Container(
      width: double.infinity,
      height: 250.h,
      color: Color(0xFFF5F5F5),
      child: Center(
        child: PageLoading(),
      ),
    );
  }

  /// 构建轮播图指示器
  Widget _buildIndicators() {
    return Positioned(
      right: widget.indicatorPosition.right,
      bottom: widget.indicatorPosition.bottom,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(widget.images.length, (index) {
          bool isActive = index == _currentIndex;
          return Container(
            margin: EdgeInsets.symmetric(horizontal: 2.w),
            width: isActive ? 16.w : 6.w,
            height: 6.h,
            decoration: BoxDecoration(
              color:
                  isActive ? Colors.white : Color.fromRGBO(255, 255, 255, 0.4),
              borderRadius: BorderRadius.circular(3.r),
            ),
          );
        }),
      ),
    );
  }

  /// 构建轮播图内容
  Widget _buildCarouselContent() {
    return PageView.builder(
      controller: _pageController,
      onPageChanged: _onPageChanged,
      itemCount: null, // 无限循环
      itemBuilder: (context, index) {
        final actualIndex = index % widget.images.length;
        final imageUrl = widget.images[actualIndex];
        final isLoaded = _imageLoadStatus[imageUrl] ?? false;

        return GestureDetector(
          onTap: () => _onCarouselTap(actualIndex),
          child: isLoaded
              ? Image.network(
                  resolveCDN(imageUrl),
                  width: double.infinity,
                  height: widget.height.h,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    return _buildErrorPlaceholder();
                  },
                )
              : _buildErrorPlaceholder(),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: widget.height.h,
      child: Stack(
        children: [
          // 显示加载状态或轮播图
          if (_isLoading) _buildLoadingIndicator() else _buildCarouselContent(),
          // 指示器 - 只在非加载状态显示
          if (!_isLoading) _buildIndicators(),
        ],
      ),
    );
  }
}
