import 'dart:io';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:image_gallery_saver/image_gallery_saver.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // 需要重新添加这个导入
import '../config/common_config.dart';
import '../../utils/tool/file_picker_util.dart';

class DownloadUtil {
  static Future<void> downloadFile(
    String url, {
    String? fileName,
    required Function(double) onProgress,
    required Function() onSuccess,
    required Function(String) onError,
    bool isShowToast = true,
  }) async {
    final context = commonConfig.getGlobalKey.currentContext;
    if (context == null) {
      print('Context is null from native call');
      return;
    }
    try {
      // 创建下载目录
      Directory? directory;
      if (Platform.isAndroid) {
        directory = await getExternalStorageDirectory();
      } else if (Platform.isIOS) {
        directory = await getApplicationDocumentsDirectory();
      }

      if (directory == null) {
        onError('无法获取存储目录');
        return;
      }

      // 创建下载目录
      String downloadsPath = '${directory.path}/Download';
      Directory downloadsDirectory = Directory(downloadsPath);
      if (!await downloadsDirectory.exists()) {
        await downloadsDirectory.create(recursive: true);
      }

      // 从URL中提取文件名
      fileName ??= url.split('/').last;
      if (fileName.isEmpty) {
        fileName = 'file_${DateTime.now().millisecondsSinceEpoch}';
      }

      String savePath = '$downloadsPath/$fileName';

      // 下载文件
      Dio dio = Dio();
      await dio.download(
        url,
        savePath,
        onReceiveProgress: (received, total) {
          if (total != -1) {
            double progress = received / total;
            onProgress(progress);
          }
        },
        options: Options(
          receiveTimeout: const Duration(minutes: 5),
          sendTimeout: const Duration(minutes: 5),
        ),
      );

      final savedVideoIdentifier = await FilePickerUtil.saveVideoToLocal(savePath);

      // 统一处理结果
      if (savedVideoIdentifier != null) {
        onSuccess();
        if (isShowToast) {
          Fluttertoast.showToast(msg: '文件已保存到相册');
        }
      } else {
        onError('保存到相册失败');
      }
    } catch (e) {
      onError('下载过程中出错: $e');
    }
  }

  static Future<bool> _checkPermission() async {
    if (Platform.isAndroid) {
      // Android 13及以上版本只需要照片权限
      if (Platform.isAndroid && await _getAndroidSdkVersion() >= 33) {
        PermissionStatus status = await Permission.photos.request();
        return status.isGranted;
      } else {
        // 旧版本需要存储权限
        PermissionStatus status = await Permission.storage.request();
        return status.isGranted;
      }
    } else if (Platform.isIOS) {
      // iOS需要照片库权限
      PermissionStatus status = await Permission.photos.request();
      print('status$status');
      return status.isGranted;
    }
    return false;
  }

  static Future<int> _getAndroidSdkVersion() async {
    final deviceInfo = DeviceInfoPlugin();
    if (Platform.isAndroid) {
      final androidInfo = await deviceInfo.androidInfo;
      return androidInfo.version.sdkInt;
    }
    return 0;
  }
}
