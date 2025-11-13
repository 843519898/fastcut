import 'dart:math';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:http/http.dart' as http;
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../provider/user_provider.dart';
import '../../config/common_config.dart' show commonConfig;

/// 检查数据是否为空或无效
bool isNotData(dynamic value) {
  return value == null || value.toString().isEmpty;
}

/// 分割数字，添加千位分隔符
String formatNumber(num number, [int precision = 0]) {
  if (number == double.infinity || number.isNaN) return '-';

  // 处理精度
  number = (number * pow(10, precision)).floor() / pow(10, precision);

  // 将数字转换为字符串
  String numStr = number.toStringAsFixed(precision);

  // 处理小数点
  List<String> parts = numStr.split('.');
  String integerPart = parts[0];
  String decimalPart = parts.length > 1 ? '.${parts[1]}' : '';

  // 添加千位分隔符
  String result = '';
  int count = 0;
  for (int i = integerPart.length - 1; i >= 0; i--) {
    if (count != 0 && count % 3 == 0) {
      result = ',' + result;
    }
    result = integerPart[i] + result;
    count++;
  }

  return result + decimalPart;
}

/// 数字转换---保留1位多余舍去
String getNumberFloorShow(num? n, [int precision = 1]) {
  if (n == null || n.isNaN) {
    return '-';
  }

  if (isNotData(n)) {
    return '-';
  }

  if (n < 0) {
    return '-${getNumberFloorShow(-n, precision)}';
  }

  if (n < 10000) {
    return splitNumber(n, precision);
  } else if (n < 100000000) {
    final w = n / 10000;
    return '${splitNumber((w * 10).floor() / 10, precision)}w';
  } else {
    final y = n / 100000000;
    return '${splitNumber((y * 100).floor() / 100, precision)}亿';
  }
}

/// 将分转换为元并格式化显示
/// [pennyNum] 分为单位的数值
/// [precision] 保留小数位数，默认为2位
String formatPenny(num? pennyNum, [int precision = 2]) {
  if (pennyNum == null || pennyNum == 0) {
    return '-';
  }
  return formatNumber(pennyNum / 100, precision);
}

/// 抖音商品数据模型
class DyItem {
  final int? jxStatus; // 精选状态
  final int? price; // 原价（分）
  final int? activityPrice; // 活动价格（分）
  final int? cosRatio; // 佣金率（分）
  final int? activityCosRatio; // 活动佣金率（分）
  final int? cosFee; // 佣金（分）
  final int? activityCosFee; // 活动佣金（分）

  DyItem({
    this.jxStatus,
    this.price,
    this.activityPrice,
    this.cosRatio,
    this.activityCosRatio,
    this.cosFee,
    this.activityCosFee,
  });
}

/// 将 asset 资源保存到 app 本地目录，并返回本地路径
/// assetPath 例：'asset/LUT/Cinnabar.cube'
Future<String> copyLutAssetToLocal(String assetPath) async {
  try {
    // 1. 读取 asset 文件内容
    final byteData = await rootBundle.load(assetPath);

    // 2. 获取 app 的临时目录
    final tempDir = await getTemporaryDirectory();
    // 保持 asset 目录结构
    final filePath = '${tempDir.path}/$assetPath';

    final file = File(filePath);

    // 3. 确保父目录存在
    await file.parent.create(recursive: true);

    if (await file.exists()) return file.path;

    // 4. 写入本地文件
    await file.writeAsBytes(byteData.buffer.asUint8List());

    print('文件已保存到本地: $filePath');
    return filePath;
  } catch (e) {
    print('文件到本地失败: $e');
    rethrow;
  }
}

Future<String> downloadToLocal(String url, String filename) async {
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/$filename');
  if (await file.exists()) return file.path;
  final response = await http.get(Uri.parse(url));
  await file.writeAsBytes(response.bodyBytes);
  return file.path;
}

/// 流式下载文件到本地（升级版：支持无数据超时）
/// [url] 下载地址
/// [filename] 文件名
/// [onProgress] 下载进度回调
/// [onError] 错误回调
/// [noDataTimeoutSeconds] 无数据超时时间，默认15秒
Future<String> streamDownloadToLocal(
  String url,
  String filename, {
  void Function(double progress)? onProgress,
  void Function(String error)? onError,
  int noDataTimeoutSeconds = 15,
}) async {
  try {
    // 验证URL的有效性
    if (url.isEmpty) {
      final errorMsg = '下载URL为空';
      print('[下载] 错误: $errorMsg');
      onError?.call(errorMsg);
      throw Exception(errorMsg);
    }

    // 验证URL格式
    Uri uri;
    try {
      uri = Uri.parse(url);
    } catch (e) {
      final errorMsg = 'URL格式解析失败: $url, 错误: $e';
      onError?.call(errorMsg);
      throw Exception(errorMsg);
    }

    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$filename');

    // 如果文件已存在则直接返回
    if (await file.exists()) {
      print('[下载] 文件已存在: ${file.path}');
      return file.path;
    }

    // 检查是否为HTTP协议，如果不是则直接返回本地路径
    if (uri.scheme != 'http' && uri.scheme != 'https') {
      print('[下载] 非HTTP协议URL，直接返回本地路径: $url');
      // 对于非HTTP协议，我们假设这是一个本地文件路径
      // 如果文件存在则返回路径，否则抛出异常
      if (await File(url).exists()) {
        return url;
      } else {
        final errorMsg = '本地文件不存在: $url';
        print('[下载] 错误: $errorMsg');
        onError?.call(errorMsg);
        throw Exception(errorMsg);
      }
    }

    print('[下载] 开始下载: $url -> $filename');
    // 创建客户端
    final client = http.Client();
    try {
      final request = http.Request('GET', uri);
      final response = await client.send(request);

      // 检查HTTP响应状态
      if (response.statusCode != 200) {
        final errorMsg = 'HTTP请求失败，状态码: ${response.statusCode}';
        print('[下载] 错误: $errorMsg');
        onError?.call(errorMsg);
        throw Exception(errorMsg);
      }

      // 获取总文件大小
      final contentLength = response.contentLength ?? 0;
      var receivedBytes = 0;

      // 创建文件流
      final sink = file.openWrite();
      bool hasError = false;
      bool finished = false;
      DateTime lastChunkTime = DateTime.now();
      Timer? timeoutTimer;

      // 定义超时处理函数
      void handleTimeout() {
        if (!finished) {
          hasError = true;
          final errMsg = '[下载] $filename 无数据超时（${noDataTimeoutSeconds}s）';
          print(errMsg);
          onError?.call('无数据超时');
          sink.close();
          client.close();
          throw Exception('无数据超时');
        }
      }

      // 启动定时器，定期检查是否超时
      timeoutTimer = Timer.periodic(Duration(seconds: 1), (_) {
        if (!finished &&
            DateTime.now().difference(lastChunkTime).inSeconds >
                noDataTimeoutSeconds) {
          handleTimeout();
        }
      });

      try {
        // 开始流式下载
        await for (final chunk in response.stream) {
          if (hasError) break;
          sink.add(chunk);
          receivedBytes += chunk.length;
          lastChunkTime = DateTime.now(); // 每收到数据更新时间戳
          // 计算下载进度
          if (contentLength > 0 && onProgress != null) {
            final progress = receivedBytes / contentLength;
            onProgress(progress);
          }
          print('[下载] $filename 已下载: $receivedBytes/$contentLength');
        }
        finished = true;
      } catch (e) {
        if (!hasError) {
          onError?.call(e.toString());
          print('[下载] $filename 下载异常: $e');
        }
        rethrow;
      } finally {
        timeoutTimer.cancel();
        await sink.close();
      }
      if (!hasError) {
        print('[下载] 完成: $filename, 路径: ${file.path}');
        return file.path;
      } else {
        throw Exception('下载失败');
      }
    } finally {
      client.close();
    }
  } catch (e) {
    onError?.call(e.toString());
    print('[下载] 总体异常: $e');
    rethrow;
  }
}

/// 抖音价格显示（Map版本）
/// [goods] 商品信息Map
/// [isHas100] 是否需要除以100，默认为true
String getJxPriceFromMap(Map<String, dynamic> goods, [bool isHas100 = false]) {
  // 从Provider获取isSensitivePrice状态
  final provider = Provider.of<UserProvider>(commonConfig.getGlobalKey.currentContext!, listen: false);
  if (provider.isSensitivePrice) {
    return '??.?';
  }
  
  if (goods['jx_status'] == 2) {
    return isHas100 ? formatPenny(goods['activity_price'], 1) : getNumberFloorShow(goods['activity_price'], 1);
  }
  return isHas100 ? formatPenny(goods['price'], 1) : getNumberFloorShow(goods['price'], 1);
}

/// 抖音销量显示
String getJxVolumeFromMap(dynamic goods, dynamic key) {
  final provider = Provider.of<UserProvider>(commonConfig.getGlobalKey.currentContext!, listen: false);
  if (provider.isSensitiveWhitelist) {
    return goods[key + '_value'];
  }

  return getNumberFloorShow(goods[key]);
}

/// 抖音佣金率显示
/// [item] 商品信息
/// [isHas100] 是否需要除以100，默认为true
String getJxRatioFromMap(Map<String, dynamic> item, [bool isHas100 = false]) {
  if (item['jx_status'] == 2) {
    final ratio = item['activity_cos_ratio'];
    return isHas100 ? formatPenny(ratio, 1) : getNumberFloorShow(ratio, 1);
  }
  final ratio = item['cos_ratio'];
  return isHas100 ? formatPenny(ratio, 1) : getNumberFloorShow(ratio, 1);
}

/// 抖音赚多少显示
/// [item] 商品信息
/// [isHas100] 是否需要除以100，默认为true
String getJxFeeFromMap(Map<String, dynamic> item, [bool isHas100 = false]) {
  if (item['jx_status'] == 2) {
    final fee = item['activity_cos_fee'];
    return getNumberFloorShow(isHas100 ? (fee ?? 0) / 100 : fee, 2);
  }
  final fee = item['cos_fee'];
  return getNumberFloorShow(isHas100 ? (fee ?? 0) / 100 : fee, 2);
}

/// 分割数字，添加千位分隔符
/// [n] 要分割的数字
/// [precision] 保留小数位数，默认为1位
String splitNumber(num n, [int precision = 1]) {
  if (n < 1000) {
    // 处理小数位数，使用floor实现多余舍去
    if (precision > 0) {
      num factor = pow(10, precision);
      num truncated = (n * factor).floor() / factor;

      // 去除末尾的零
      return truncated
          .toString()
          .replaceAll(RegExp(r'\.0+$'), '')
          .replaceAll(RegExp(r'(\.\d*?)0+$'), r'$1');
    }
    return n.toString();
  } else {
    // 处理小数位数，使用floor实现多余舍去
    num factor = pow(10, precision);
    num truncated = (n * factor).floor() / factor;

    // 分割整数和小数部分
    String numStr = truncated.toString();

    // 去除末尾的零
    numStr = numStr
        .replaceAll(RegExp(r'\.0+$'), '')
        .replaceAll(RegExp(r'(\.\d*?)0+$'), r'$1');

    List<String> parts = numStr.split('.');
    String integerPart = parts[0];
    String decimalPart = parts.length > 1 ? '.${parts[1]}' : '';

    // 对整数部分添加千位分隔符
    String formattedInteger = integerPart.replaceAllMapped(
        RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]},');

    return formattedInteger + decimalPart;
  }
}

/// 根据宽度调整CDN (OSS) 图片URL的尺寸。
/// [w] 目标宽度。实际应用到URL上的宽度将是 `2 * w`。
/// [url] 原始图片的URL。
/// 如果原始URL为null或为空，则直接返回原始URL。
/// 否则，它会向URL追加OSS图片处理参数以调整尺寸。
/// 例如：`x-oss-process=image/resize,w_<calculated_width>`
String solveCdnImgUrlResize(int w, String? url) {
  // 如果URL为空或无效，则直接返回
  if (url == null || url.isEmpty) {
    return url.toString();
  }

  // 判断URL中是否已存在查询参数，以决定使用 '?' 还是 '&' 连接符
  final String separator = url.contains('?') ? '&' : '?';

  // 构建并返回新的URL，包含OSS图片缩放指令
  // 注意：根据原始JavaScript逻辑，宽度参数为 2 * w
  return '$url${separator}x-oss-process=image/resize,w_${2 * w}';
}

/// 防抖工具类
/// 用于处理频繁触发的事件，确保在指定时间内只执行一次
/// 使用示例：
/// ```dart
/// final debouncer = CxDebouncer(milliseconds: 500);
///
/// // 在需要防抖的地方调用
/// debouncer.run(() {
///   // 你的代码
/// });
///
/// // 在不需要时释放资源
/// @override
/// void dispose() {
///   debouncer.dispose();
///   super.dispose();
/// }
/// ```
class CxDebouncer {
  Timer? _timer;
  final int milliseconds;

  CxDebouncer({this.milliseconds = 500});

  void run(VoidCallback action) {
    _timer?.cancel();
    _timer = Timer(Duration(milliseconds: milliseconds), action);
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
  }
}


String? getCurrentTopRoute(context) {
  NavigatorState? navigator = Navigator.of(context);
  Route<dynamic>? topRoute;
  navigator.popUntil((route) {
    topRoute = route;
    return true;
  });
  return topRoute?.settings.name;
}

/// 检查商品是否包含指定标签ID
/// [goods] 商品信息Map
/// [tagId] 要检查的标签ID
bool hasSpecificTag(Map<String, dynamic> goods, String tagId) {
  final tagList = goods['tag_list'] as List?;
  if (tagList == null || tagList.isEmpty) return false;
  
  return tagList.any((tag) => tag['id'] == tagId);
}