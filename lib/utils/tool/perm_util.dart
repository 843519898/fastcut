import 'dart:io';
import 'package:permission_handler/permission_handler.dart';
import 'deviceInfo_util.dart';

/// 权限申请相关方法
class PermUtil {
  /// 基础权限申请（按需申请，遵循最小权限原则）
  static Future<void> initPermissions() async {
    // 不在启动时申请任何权限，所有权限在实际使用时按需申请
    // 这样可以避免不必要的权限弹窗，提供更好的用户体验
  }

  /// 存储权限申请
  static Future<bool> storagePerm() async {
    if (Platform.isAndroid) {
      int androidInfoSdkVersion = await getAndroidInfoSdkVersion();

      // Android 13+ (API 33+) 使用新的媒体权限模型
      if (androidInfoSdkVersion >= 33) {
        // 检查图片和视频权限
        PermissionStatus photosStatus = await Permission.photos.status;
        PermissionStatus videosStatus = await Permission.videos.status;
        
        if (photosStatus != PermissionStatus.granted || videosStatus != PermissionStatus.granted) {
          final statuses = await [Permission.photos, Permission.videos].request();
          return statuses[Permission.photos] == PermissionStatus.granted &&
                 statuses[Permission.videos] == PermissionStatus.granted;
        }
        return true;
      }
      // Android 11-12 (API 30-32) 使用MANAGE_EXTERNAL_STORAGE
      else if (androidInfoSdkVersion >= 30) {
        PermissionStatus status = await Permission.manageExternalStorage.status;
        if (status != PermissionStatus.granted) {
          final statuses = await [Permission.manageExternalStorage].request();
          return statuses[Permission.manageExternalStorage] == PermissionStatus.granted;
        }
        return true;
      }
      // Android 10及以下使用传统存储权限
      else {
        PermissionStatus status = await Permission.storage.status;
        if (status != PermissionStatus.granted) {
          final statuses = await [Permission.storage].request();
          return statuses[Permission.storage] == PermissionStatus.granted;
        }
        return true;
      }
    } else {
      // 其他平台暂不处理
      return true;
    }
  }

  /// 相册权限申请
  static Future<bool> cameraPerm() async {
    PermissionStatus status = await Permission.camera.status;
    if (status != PermissionStatus.granted) {
      final statuses = await [Permission.camera].request(); // 请求权限
      return statuses[Permission.camera] == PermissionStatus.granted;
    }
    return true;
  }

  /// 媒体文件访问权限申请（针对Android 13+新权限模型）
  /// 只申请图片和视频权限，遵循最小权限原则
  static Future<bool> mediaAccessPerm() async {
    if (Platform.isAndroid) {
      int androidInfoSdkVersion = await getAndroidInfoSdkVersion();
      
      // Android 13+ (API 33+) 需要新的媒体权限
      if (androidInfoSdkVersion >= 33) {
        // 只检查图片和视频权限（移除audio权限，遵循最小权限原则）
        PermissionStatus photosStatus = await Permission.photos.status;
        PermissionStatus videosStatus = await Permission.videos.status;
        
        List<Permission> needRequestPermissions = [];
        
        if (photosStatus != PermissionStatus.granted) {
          needRequestPermissions.add(Permission.photos);
        }
        if (videosStatus != PermissionStatus.granted) {
          needRequestPermissions.add(Permission.videos);
        }
        
        if (needRequestPermissions.isNotEmpty) {
          final statuses = await needRequestPermissions.request();
          
          // 检查是否所有权限都获得了
          bool allGranted = true;
          for (Permission permission in needRequestPermissions) {
            if (statuses[permission] != PermissionStatus.granted) {
              allGranted = false;
              break;
            }
          }
          return allGranted;
        }
        return true;
      } else {
        // 对于Android 13以下版本，使用存储权限
        return await storagePerm();
      }
    } else {
      // iOS使用照片权限
      PermissionStatus status = await Permission.photos.status;
      if (status != PermissionStatus.granted) {
        final statuses = await [Permission.photos].request();
        return statuses[Permission.photos] == PermissionStatus.granted;
      }
      return true;
    }
  }

  /// 音频权限申请（仅在需要音频功能时调用）
  static Future<bool> audioPerm() async {
    if (Platform.isAndroid) {
      int androidInfoSdkVersion = await getAndroidInfoSdkVersion();
      
      // Android 13+ 使用新的音频权限
      if (androidInfoSdkVersion >= 33) {
        PermissionStatus status = await Permission.audio.status;
        if (status != PermissionStatus.granted) {
          final statuses = await [Permission.audio].request();
          return statuses[Permission.audio] == PermissionStatus.granted;
        }
        return true;
      } else {
        // Android 12及以下使用存储权限
        return await storagePerm();
      }
    } else {
      // iOS使用麦克风权限
      PermissionStatus status = await Permission.microphone.status;
      if (status != PermissionStatus.granted) {
        final statuses = await [Permission.microphone].request();
        return statuses[Permission.microphone] == PermissionStatus.granted;
      }
      return true;
    }
  }
}
