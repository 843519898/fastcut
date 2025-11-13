import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// 图标管理类 - 支持多种使用方式
///
/// 使用示例：
/// ```dart
/// // 方式1：直接使用常量（保持原有方式）
/// SvgIcon(KJIcons.wechat)
/// SvgIcon(KJIcons.apple)
///
/// // 方式2：直接使用文件名（推荐新方式）
/// SvgIcon.name('my_icon')
/// 'my_icon'.toSvgIcon()
///
/// // 方式3：指定文件夹
/// SvgIcon('my_icon'.assetIconInFolder('images/login'))
/// 'my_icon'.toSvgIconInFolder('images/login')
///
/// // 方式4：使用预定义的文件夹方法
/// SvgIcon('my_icon'.loginIcon)
/// SvgIcon('my_icon'.homeIcon)
/// SvgIcon('my_icon'.tabIcon)
///
/// // 方式5：完整路径
/// KJIcons.fromFileName('images/login/my_icon')
/// KJIcons.fromFileName('images/login/my_icon.png')
///
/// // 方式6：使用预定义的图标名称
/// SvgIcon.fromKJ('wechat')
/// SvgIcon('wechat'.kjIcon)
/// ```
class KJIcons {
  // 保留原有的常量定义，支持 KJIcons.wechat 的使用方式
  static const String wechat = 'asset/images/login/wechat.svg';
  static const String apple = 'asset/images/login/apple.svg';
  static const String eyeOpen = 'asset/images/login/eye-open.svg';
  static const String eyeClosed = 'asset/images/login/eye-closed.svg';
  static const String close = 'asset/images/login/close.svg';

  // 图标路径映射，用于字符串名称查找
  static const Map<String, String> _iconPaths = {
    'wechat': wechat,
    'apple': apple,
    'eyeOpen': eyeOpen,
    'eyeClosed': eyeClosed,
    'close': close,
  };

  /// 获取图标资源路径
  static String getIconAsset(String name) {
    return _iconPaths[name] ?? _iconPaths['book']!; // 默认图标
  }

  /// 直接通过文件名或路径获取图标 - 支持子文件夹
  static String fromFileName(String fileName, {String? folder}) {
    // 如果 fileName 已经包含路径分隔符，直接使用
    if (fileName.contains('/')) {
      String extension = fileName.contains('.') ? '' : '.svg';
      return fileName.startsWith('asset/')
          ? '$fileName$extension'
          : 'asset/$fileName$extension';
    }

    // 如果指定了文件夹
    if (folder != null) {
      String cleanFolder =
          folder.startsWith('asset/') ? folder : 'asset/$folder';
      if (!cleanFolder.endsWith('/')) cleanFolder += '/';
      String extension = fileName.contains('.') ? '' : '.svg';
      return '$cleanFolder$fileName$extension';
    }

    // 默认情况：直接在 asset/ 下
    String extension = fileName.contains('.') ? '' : '.svg';
    return 'asset/$fileName$extension';
  }

  /// 从登录页面文件夹获取图标
  static String fromLogin(String fileName) {
    return fromFileName(fileName, folder: 'images/login');
  }

  /// 从首页文件夹获取图标
  static String fromHome(String fileName) {
    return fromFileName(fileName, folder: 'images/home');
  }

  /// 从标签页文件夹获取图标
  static String fromTabs(String fileName) {
    return fromFileName(fileName, folder: 'images/tabs');
  }

  /// 获取所有可用的图标名称
  static List<String> get availableIcons => _iconPaths.keys.toList();
}

/// 自定义 SVG 图标组件
class SvgIcon extends StatelessWidget {
  final String asset; // SVG 资产路径
  final Color? color; // 图标颜色（可选）
  final double? width; // 宽度
  final double? height; // 高度

  const SvgIcon(this.asset, {Key? key, this.color, this.width, this.height})
      : super(key: key);

  /// 通过图标名称创建 SVG 图标
  const SvgIcon.name(String iconName,
      {Key? key, this.color, this.width, this.height})
      : asset = 'asset/$iconName.svg',
        super(key: key);

  /// 通过 KJIcons 的预定义名称创建图标
  SvgIcon.fromKJ(String kjIconName,
      {Key? key, this.color, this.width, this.height})
      : asset = KJIcons.getIconAsset(kjIconName),
        super(key: key);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: SvgPicture.asset(
        asset,
        fit: BoxFit.contain,
        colorFilter:
            color != null ? ColorFilter.mode(color!, BlendMode.srcIn) : null,
      ),
    );
  }
}

/// 扩展方法让使用更简单
extension KJIconsExtension on String {
  /// 将字符串转换为 KJ 图标路径
  String get kjIcon => KJIcons.getIconAsset(this);

  /// 将字符串转换为 assets 路径
  String get assetIcon => KJIcons.fromFileName(this);

  /// 将字符串转换为指定文件夹下的 assets 路径
  String assetIconInFolder(String folder) =>
      KJIcons.fromFileName(this, folder: folder);

  /// 从登录页面文件夹获取图标
  String get loginIcon => KJIcons.fromLogin(this);

  /// 从首页文件夹获取图标
  String get homeIcon => KJIcons.fromHome(this);

  /// 从标签页文件夹获取图标
  String get tabIcon => KJIcons.fromTabs(this);

  /// 创建 SvgIcon 组件
  SvgIcon toSvgIcon({Color? color, double? width, double? height}) {
    return SvgIcon.name(this, color: color, width: width, height: height);
  }

  /// 创建指定文件夹下的 SvgIcon 组件
  SvgIcon toSvgIconInFolder(String folder,
      {Color? color, double? width, double? height}) {
    return SvgIcon(assetIconInFolder(folder),
        color: color, width: width, height: height);
  }
}
