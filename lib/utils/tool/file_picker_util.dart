import 'dart:io';
import 'dart:math' as math;
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:path_provider/path_provider.dart';
import 'package:ffmpeg_kit_flutter/ffprobe_kit.dart';
import 'package:ffmpeg_kit_flutter/ffmpeg_kit.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:wechat_assets_picker/wechat_assets_picker.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:jh_debug/jh_debug.dart' show jhDebug;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_gallery_saver/image_gallery_saver.dart';
import '../../../config/common_config.dart';

/// 文件类型枚举
enum FilePickerType {
  image, // 图片
  video, // 视频
  all // 所有文件
}

/// 文件选择工具类
/// 支持选择本地图片和视频文件，包含权限检查和文件处理
class FilePickerUtil {
  static final ImagePicker _imagePicker = ImagePicker();

  /// 检查并请求存储权限
  /// 返回是否获得权限
  static Future<bool> checkAndRequestPermission() async {
    try {
      if (Platform.isAndroid) {
        int sdkVersion = await _getAndroidSdkVersion();

        // Android 13+ (API 33+) 使用新的媒体权限模型
        if (sdkVersion >= 33) {
          // 请求图片和视频权限
          Map<Permission, PermissionStatus> statuses = await [
            Permission.photos,
            Permission.videos,
          ].request();

          return statuses[Permission.photos] == PermissionStatus.granted &&
              statuses[Permission.videos] == PermissionStatus.granted;
        }
        // Android 11-12 (API 30-32) 使用MANAGE_EXTERNAL_STORAGE
        else if (sdkVersion >= 30) {
          PermissionStatus status =
              await Permission.manageExternalStorage.request();
          return status.isGranted;
        }
        // Android 10及以下使用传统存储权限
        else {
          PermissionStatus status = await Permission.storage.request();
          return status.isGranted;
        }
      } else if (Platform.isIOS) {
        // iOS需要照片库权限
        PermissionStatus status = await Permission.photos.request();
        return status.isGranted;
      }
      return false;
    } catch (e) {
      print('权限检查失败: $e');
      return false;
    }
  }

  /// 获取Android SDK版本
  static Future<int> _getAndroidSdkVersion() async {
    try {
      if (Platform.isAndroid) {
        final androidInfo = await DeviceInfoPlugin().androidInfo;
        return androidInfo.version.sdkInt;
      }
      return 0;
    } catch (e) {
      print('获取Android SDK版本失败: $e');
      return 0;
    }
  }

  /// 使用image_picker选择图片
  /// 返回选择的图片文件路径列表
  static Future<List<String>> pickImages({
    int maxImages = 9,
    int quality = 80, // 图片质量，1-100
  }) async {
    try {
      // 检查权限
      bool hasPermission = await checkAndRequestPermission();
      if (!hasPermission) {
        Fluttertoast.showToast(msg: '需要存储权限才能选择图片');
        return [];
      }

      // 选择图片
      final List<XFile> images = await _imagePicker.pickMultiImage(
        imageQuality: quality,
        maxWidth: 1920,
        maxHeight: 1080,
      );

      if (images.isEmpty) {
        return [];
      }

      // 限制选择数量
      final selectedImages = images.take(maxImages).toList();

      // 转换为文件路径列表
      List<String> imagePaths = [];
      for (XFile image in selectedImages) {
        imagePaths.add(image.path);
      }

      print('选择了 ${imagePaths.length} 张图片');
      return imagePaths;
    } catch (e) {
      print('选择图片失败: $e');
      Fluttertoast.showToast(msg: '选择图片失败: $e');
      return [];
    }
  }

  /// 使用image_picker选择视频
  /// 返回选择的视频文件路径列表
  static Future<List<String>> pickVideos({
    int maxVideos = 5,
    Duration maxDuration = const Duration(minutes: 10),
  }) async {
    try {
      // 直接尝试打开相册选择视频
      final XFile? video = await _imagePicker.pickVideo(
        source: ImageSource.gallery,
        maxDuration: maxDuration,
      );

      if (video == null) {
        return [];
      }

      // 转换为文件路径列表
      List<String> videoPaths = [video.path];

      print('选择了 ${videoPaths.length} 个视频');
      return videoPaths;
    } catch (e) {
      print('选择视频失败: $e');

      // 如果是权限问题，尝试请求权限
      if (e is PlatformException &&
          (e.code == 'photo_access_denied' || e.code == 'permission_denied')) {
        bool hasPermission = await checkAndRequestPermission();
        if (hasPermission) {
          // 获得权限后重试
          return pickVideos(maxVideos: maxVideos, maxDuration: maxDuration);
        } else {
          Fluttertoast.showToast(msg: '需要存储权限才能选择视频');
        }
      } else {
        Fluttertoast.showToast(msg: '选择视频失败');
      }
      return [];
    }
  }

  /// 使用wechat_assets_picker选择文件（iOS）或file_picker（Android）
  /// 支持同时选择图片和视频文件
  static Future<List<String>> pickFiles({
    FilePickerType fileType = FilePickerType.all,
    int maxFiles = 10,
    BuildContext? context,
  }) async {
    try {
      // 检查权限
      bool hasPermission = await checkAndRequestPermission();
      if (!hasPermission) {
        Fluttertoast.showToast(msg: '需要存储权限才能选择文件');
        return [];
      }

      // iOS使用wechat_assets_picker打开相册
      if (Platform.isIOS) {
        // 配置过滤选项
        FilterOptionGroup filter;
        switch (fileType) {
          case FilePickerType.image:
            filter = FilterOptionGroup(
              imageOption: const FilterOption(
                sizeConstraint: SizeConstraint(
                  maxHeight: 1920,
                  maxWidth: 1080,
                ),
              ),
            );
            break;
          case FilePickerType.video:
            filter = FilterOptionGroup(
              videoOption: const FilterOption(
                durationConstraint: DurationConstraint(
                  max: Duration(minutes: 10),
                ),
              ),
            );
            break;
          case FilePickerType.all:
            filter = FilterOptionGroup(
              imageOption: const FilterOption(
                sizeConstraint: SizeConstraint(
                  maxHeight: 1920,
                  maxWidth: 1080,
                ),
              ),
              videoOption: const FilterOption(
                durationConstraint: DurationConstraint(
                  max: Duration(minutes: 10),
                ),
              ),
            );
            break;
        }

        // 配置选择器
        print('开始调用AssetPicker.pickAssets...');
        List<AssetEntity>? assets;
        try {
          final effectiveContext = context ?? jhDebug.getNavigatorKey.currentContext;
          if (effectiveContext == null) {
            throw Exception('无法获取有效的BuildContext');
          }
          
          // 确保context是有效的
          if (!effectiveContext.mounted) {
            throw Exception('BuildContext已经被释放');
          }
          
          print('准备使用context调用AssetPicker: ${effectiveContext.toString()}');
          assets = await AssetPicker.pickAssets(
            effectiveContext,
            pickerConfig: AssetPickerConfig(
                maxAssets: maxFiles, // 最大选择数量
                selectedAssets: [], // 已选择的资源
                requestType: RequestType.common, // 请求类型
                themeColor: const Color(0xFF00BC56), // 主题色
                textDelegate: const AssetPickerTextDelegate(), // 文本本地化
                filterOptions: filter, // 过滤选项
                gridCount: 4 // 一行显示的数量
                ),
          );
          print('AssetPicker.pickAssets 调用成功，选择的资源数量: ${assets?.length ?? 0}');
        } catch (e) {
          print('AssetPicker.pickAssets 调用失败: $e');
          throw Exception('选择文件失败: $e');
        }

        if (assets == null || assets.isEmpty) {
          return [];
        }

              // 获取文件路径
      List<String> filePaths = [];
      for (var asset in assets) {
        try {
          print('开始处理资源: ${asset.id}');
          
          // 首先获取文件类型
          final type = asset.type;
          print('资源类型: $type');
          
          // 获取原始文件
          print('尝试获取文件...');
          final file = await asset.originFile;
          if (file == null) {
            print('无法获取原始文件');
            continue;
          }
          
          print('成功获取文件，检查文件是否存在...');
          if (!await file.exists()) {
            print('文件不存在');
            continue;
          }
          
          String filePath = file.path;
          print('获取到文件路径: $filePath');
          
          // 再次验证文件路径
          if (filePath.isEmpty) {
            print('文件路径为空');
            continue;
          }
          
          // 最后一次验证文件是否存在
          final finalCheck = File(filePath);
          if (!await finalCheck.exists()) {
            print('最终检查：文件不存在');
            continue;
          }
          
          // 所有检查都通过，添加文件路径
          filePaths.add(filePath);
          print('成功添加文件到列表: $filePath');
          
        } catch (e, stackTrace) {
          print('处理资源文件时出错: $e');
          print('错误堆栈: $stackTrace');
          continue;
        }
      }

      print('选择了 ${filePaths.length} 个文件');
      if (filePaths.isEmpty) {
        throw Exception('没有选择到有效的文件');
      }
      return filePaths;
      }

      // Android继续使用FilePicker
      // 默认打开最近文件层
      FileType pickerType = FileType.any;
      List<String>? allowedExtensions = null;

      // 如果指定了特定文件类型，则应用过滤
      if (fileType != FilePickerType.all) {
        pickerType = FileType.custom;
        switch (fileType) {
          case FilePickerType.image:
            allowedExtensions = ['jpg', 'jpeg', 'png', 'gif', 'bmp', 'webp'];
            break;
          case FilePickerType.video:
            allowedExtensions = [
              'mp4',
              'avi',
              'mov',
              'mkv',
              'wmv',
              'flv',
              'webm'
            ];
            break;
          case FilePickerType.all:
            // 这种情况不会发生，因为已经在外面处理了
            break;
        }
      }

      // 选择文件
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: pickerType,
        allowedExtensions: allowedExtensions,
        allowMultiple: true,
        withData: false,
        withReadStream: true,
      );

      if (result == null || result.files.isEmpty) {
        return [];
      }

      // 限制选择数量
      final selectedFiles = result.files.take(maxFiles).toList();

      // 获取文件路径
      List<String> filePaths = [];
      for (PlatformFile file in selectedFiles) {
        if (file.path != null) {
          filePaths.add(file.path!);
        }
      }

      print('选择了 ${filePaths.length} 个文件');
      return filePaths;
    } catch (e) {
      print('选择文件失败: $e');
      Fluttertoast.showToast(msg: '选择文件失败: $e');
      return [];
    }
  }

  /// 获取文件信息
  /// 返回包含文件基本信息的Map
  static Future<Map<String, dynamic>> getFileInfo(String filePath) async {
    try {
      if (filePath.isEmpty) {
        throw Exception('文件路径为空');
      }
      
      final file = File(filePath);
      if (!await file.exists()) {
        throw Exception('文件不存在: $filePath');
      }
      
      // 检查文件是否可读
      try {
        await file.readAsBytes();
      } catch (e) {
        throw Exception('文件无法读取: $filePath, 错误: $e');
      }

      final stat = await file.stat();
      final fileName = filePath.split('/').last;
      final fileExtension = fileName.split('.').last.toLowerCase();

      // 判断文件类型
      bool isImage =
          ['jpg', 'jpeg', 'png', 'gif', 'bmp', 'webp'].contains(fileExtension);
      bool isVideo = ['mp4', 'avi', 'mov', 'mkv', 'wmv', 'flv', 'webm']
          .contains(fileExtension);

      Map<String, dynamic> fileInfo = {
        'path': filePath,
        'name': fileName,
        'size': stat.size,
        'modified': stat.modified,
        'isImage': isImage,
        'isVideo': isVideo,
        'extension': fileExtension,
        'duration': null, // 视频时长，稍后获取
      };

      // 如果是视频文件，获取时长
      if (isVideo) {
        try {
          final session = await FFprobeKit.execute(
              '-v quiet -print_format json -show_format "$filePath"');
          final output = await session.getOutput();
          if (output != null && output.isNotEmpty) {
            final jsonData = json.decode(output);
            if (jsonData['format'] != null) {
              final duration =
                  double.tryParse(jsonData['format']['duration'] ?? '0');
              fileInfo['duration'] = duration;
            }
          }
        } catch (e) {
          print('获取视频时长失败: $e');
        }
      }

      return fileInfo;
    } catch (e) {
      print('获取文件信息失败: $e');
      throw Exception('获取文件信息失败: $e');
    }
  }

  /// 批量获取文件信息
  /// 返回文件信息列表
  static Future<List<Map<String, dynamic>>> getFilesInfo(
      List<String> filePaths) async {
    List<Map<String, dynamic>> filesInfo = [];

    for (String filePath in filePaths) {
      try {
        final fileInfo = await getFileInfo(filePath);
        filesInfo.add(fileInfo);
      } catch (e) {
        print('获取文件信息失败: $filePath, $e');
        // 跳过失败的文件，继续处理其他文件
      }
    }

    return filesInfo;
  }

  /// 复制文件到应用临时目录
  /// 返回临时文件路径
  static Future<String> copyToTempDirectory(String sourcePath) async {
    try {
      final sourceFile = File(sourcePath);
      if (!await sourceFile.exists()) {
        throw Exception('源文件不存在: $sourcePath');
      }

      final tempDir = await getTemporaryDirectory();
      final fileName = sourcePath.split('/').last;
      final tempPath = '${tempDir.path}/$fileName';

      // 复制文件
      await sourceFile.copy(tempPath);

      print('文件已复制到临时目录: $tempPath');
      return tempPath;
    } catch (e) {
      print('复制文件失败: $e');
      throw Exception('复制文件失败: $e');
    }
  }

  /// 批量复制文件到临时目录
  /// 返回临时文件路径列表
  static Future<List<String>> copyFilesToTempDirectory(
      List<String> sourcePaths) async {
    List<String> tempPaths = [];

    for (String sourcePath in sourcePaths) {
      try {
        final tempPath = await copyToTempDirectory(sourcePath);
        tempPaths.add(tempPath);
      } catch (e) {
        print('复制文件失败: $sourcePath, $e');
        // 跳过失败的文件，继续处理其他文件
      }
    }

    return tempPaths;
  }

  /// 生成缩略图
  /// 对于图片文件，直接返回原路径
  /// 对于视频文件，使用FFmpeg生成缩略图
  static Future<String> generateThumbnail(String filePath) async {
    try {
      final file = File(filePath);
      if (!await file.exists()) {
        throw Exception('文件不存在: $filePath');
      }

      final fileName = filePath.split('/').last;
      final fileExtension = fileName.split('.').last.toLowerCase();

      // 判断文件类型
      bool isImage =
          ['jpg', 'jpeg', 'png', 'gif', 'bmp', 'webp'].contains(fileExtension);
      bool isVideo = ['mp4', 'avi', 'mov', 'mkv', 'wmv', 'flv', 'webm']
          .contains(fileExtension);

      if (isImage) {
        // 图片文件直接返回原路径作为缩略图
        print('图片文件，使用原路径作为缩略图: $filePath');
        return filePath;
      } else if (isVideo) {
        // 视频文件生成缩略图
        return await _generateVideoThumbnail(filePath);
      } else {
        // 不支持的文件类型，返回空字符串
        print('不支持的文件类型: $fileExtension');
        return '';
      }
    } catch (e) {
      print('生成缩略图失败: $e');
      return '';
    }
  }

  /// 生成视频缩略图
  /// 使用FFmpeg从视频的第一帧生成缩略图
  static Future<String> _generateVideoThumbnail(String videoPath) async {
    try {
      // 获取临时目录
      final tempDir = await getTemporaryDirectory();
      final fileName = videoPath.split('/').last;
      final nameWithoutExtension = fileName.split('.').first;
      final thumbnailPath =
          '${tempDir.path}/thumb_${nameWithoutExtension}_${DateTime.now().millisecondsSinceEpoch}.jpg';

      // 使用FFmpeg生成缩略图
      // -ss 0: 从第0秒开始
      // -vframes 1: 只取1帧
      // -q:v 2: 高质量输出
      // -vf scale=320:240: 缩放到320x240
      final session = await FFmpegKit.execute(
          '-i "$videoPath" -ss 0 -vframes 1 -q:v 2 -vf scale=320:240 "$thumbnailPath"');
      final returnCode = await session.getReturnCode();

      if (returnCode?.isValueSuccess() == true) {
        print('视频缩略图生成成功: $thumbnailPath');
        return thumbnailPath;
      } else {
        print('视频缩略图生成失败，返回码: $returnCode');
        // 如果生成失败，尝试不缩放的方式
        final fallbackPath =
            '${tempDir.path}/thumb_fallback_${nameWithoutExtension}_${DateTime.now().millisecondsSinceEpoch}.jpg';
        final fallbackSession = await FFmpegKit.execute(
            '-i "$videoPath" -ss 0 -vframes 1 -q:v 2 "$fallbackPath"');
        final fallbackReturnCode = await fallbackSession.getReturnCode();

        if (fallbackReturnCode?.isValueSuccess() == true) {
          print('视频缩略图生成成功(无缩放): $fallbackPath');
          return fallbackPath;
        } else {
          print('视频缩略图生成完全失败');
          return '';
        }
      }
    } catch (e) {
      print('生成视频缩略图失败: $e');
      return '';
    }
  }

  /// 批量生成缩略图
  /// 返回缩略图路径列表
  static Future<List<String>> generateThumbnails(List<String> filePaths) async {
    List<String> thumbnailPaths = [];

    for (String filePath in filePaths) {
      try {
        final thumbnailPath = await generateThumbnail(filePath);
        thumbnailPaths.add(thumbnailPath);
      } catch (e) {
        print('生成缩略图失败: $filePath, $e');
        thumbnailPaths.add(''); // 添加空字符串表示失败
      }
    }

    return thumbnailPaths;
  }

  /// 清理临时缩略图文件
  /// 删除指定路径的缩略图文件
  static Future<void> cleanupThumbnail(String thumbnailPath) async {
    try {
      if (thumbnailPath.isNotEmpty) {
        final file = File(thumbnailPath);
        if (await file.exists()) {
          await file.delete();
          print('已删除临时缩略图: $thumbnailPath');
        }
      }
    } catch (e) {
      print('删除缩略图失败: $e');
    }
  }

  /// 批量清理临时缩略图文件
  static Future<void> cleanupThumbnails(List<String> thumbnailPaths) async {
    for (String thumbnailPath in thumbnailPaths) {
      await cleanupThumbnail(thumbnailPath);
    }
  }

  /// 视频转码配置
  /// 将视频转换为标准格式：1080x1920分辨率，H.264编码，AAC音频，30帧
  static Future<String> transcodeVideo(String inputPath) async {
    try {
      print('开始转码视频: $inputPath');

      // 获取临时目录
      final tempDir = await getTemporaryDirectory();
      final fileName = inputPath.split('/').last;
      final nameWithoutExtension = fileName.split('.').first;
      final outputPath =
          '${tempDir.path}/transcoded_${nameWithoutExtension}_${DateTime.now().millisecondsSinceEpoch}.mp4';

      // FFmpeg转码参数说明：
      // -i: 输入文件
      // -c:v libx264: 视频编码器使用H.264
      // -c:a aac: 音频编码器使用AAC
      // -vf scale=1080:1920: 将视频缩放到1080x1920分辨率
      // -r 30: 设置帧率为30fps
      // -preset medium: 编码预设，平衡质量和速度
      // -crf 23: 恒定质量因子，23是默认值，质量较好
      // -movflags +faststart: 优化MP4文件结构，便于流媒体播放
      // -y: 覆盖输出文件（如果存在）
      final ffmpegCommand =
          '-i "$inputPath" -c:v libx264 -c:a aac -vf scale=1080:1920 -r 30 -preset medium -crf 23 -movflags +faststart -y "$outputPath"';

      print('执行FFmpeg命令: $ffmpegCommand');

      final session = await FFmpegKit.execute(ffmpegCommand);
      final returnCode = await session.getReturnCode();
      final output = await session.getOutput();
      final logs = await session.getLogs();

      // 打印转码日志
      for (var log in logs) {
        print('FFmpeg日志: ${log.getMessage()}');
      }

      if (returnCode?.isValueSuccess() == true) {
        print('视频转码成功: $outputPath');

        // 验证输出文件是否存在
        final outputFile = File(outputPath);
        if (await outputFile.exists()) {
          final fileSize = await outputFile.length();
          print('转码后文件大小: ${(fileSize / 1024 / 1024).toStringAsFixed(2)} MB');
          return outputPath;
        } else {
          throw Exception('转码后的文件不存在: $outputPath');
        }
      } else {
        print('视频转码失败，返回码: $returnCode');
        print('FFmpeg输出: $output');

        // 尝试使用更简单的转码参数
        return await _transcodeVideoFallback(inputPath, outputPath);
      }
    } catch (e) {
      print('视频转码失败: $e');
      throw Exception('视频转码失败: $e');
    }
  }

  /// 备用转码方法
  /// 使用更简单的参数进行转码
  static Future<String> _transcodeVideoFallback(
      String inputPath, String outputPath) async {
    try {
      print('尝试备用转码方法');

      // 使用更简单的转码参数
      final ffmpegCommand =
          '-i "$inputPath" -c:v libx264 -c:a aac -vf scale=1080:1920 -r 30 -y "$outputPath"';

      print('执行备用FFmpeg命令: $ffmpegCommand');

      final session = await FFmpegKit.execute(ffmpegCommand);
      final returnCode = await session.getReturnCode();

      if (returnCode?.isValueSuccess() == true) {
        print('备用转码成功: $outputPath');
        return outputPath;
      } else {
        throw Exception('备用转码也失败了');
      }
    } catch (e) {
      print('备用转码失败: $e');
      throw Exception('备用转码失败: $e');
    }
  }

  /// 批量转码视频
  /// 返回转码后的文件路径列表
  static Future<List<String>> transcodeVideos(List<String> videoPaths) async {
    List<String> transcodedPaths = [];

    for (String videoPath in videoPaths) {
      try {
        final transcodedPath = await transcodeVideo(videoPath);
        transcodedPaths.add(transcodedPath);
      } catch (e) {
        print('转码视频失败: $videoPath, $e');
        // 如果转码失败，使用原文件路径
        transcodedPaths.add(videoPath);
      }
    }

    return transcodedPaths;
  }

  /// 检查视频是否需要转码
  /// 检查视频是否符合标准格式要求
  static Future<bool> needsTranscoding(String videoPath) async {
    try {
      // 使用FFprobe获取视频信息
      final session = await FFprobeKit.execute(
          '-v quiet -print_format json -show_streams -show_format "$videoPath"');
      final output = await session.getOutput();

      if (output == null || output.isEmpty) {
        print('无法获取视频信息，假设需要转码');
        return true;
      }

      final jsonData = json.decode(output);
      final streams = jsonData['streams'] as List;

      // 查找视频流
      Map<String, dynamic>? videoStream;
      for (var stream in streams) {
        if (stream['codec_type'] == 'video') {
          videoStream = stream;
          break;
        }
      }

      if (videoStream == null) {
        print('未找到视频流，需要转码');
        return true;
      }

      // 检查分辨率
      final width = videoStream['width'];
      final height = videoStream['height'];
      bool correctResolution = width == 1080 && height == 1920;

      // 检查编码格式
      final codecName = videoStream['codec_name'];
      bool correctCodec = codecName == 'h264';

      // 检查帧率
      final frameRate = videoStream['r_frame_rate'];
      bool correctFrameRate = frameRate == '30/1' || frameRate == '30';

      print('视频信息检查:');
      print('  分辨率: ${width}x${height} (需要: 1080x1920)');
      print('  编码: $codecName (需要: h264)');
      print('  帧率: $frameRate (需要: 30)');

      bool needsTranscode =
          !correctResolution || !correctCodec || !correctFrameRate;
      print('需要转码: $needsTranscode');

      return needsTranscode;
    } catch (e) {
      print('检查视频格式失败: $e');
      return true; // 出错时假设需要转码
    }
  }

  /// 智能转码
  /// 只对需要转码的视频进行转码，符合标准的视频直接返回原路径
  static Future<String> smartTranscodeVideo(String videoPath) async {
    try {
      // 检查是否需要转码
      bool needsTranscode = await needsTranscoding(videoPath);

      if (needsTranscode) {
        print('视频需要转码，开始转码...');
        return await transcodeVideo(videoPath);
      } else {
        print('视频已符合标准格式，无需转码');
        return videoPath;
      }
    } catch (e) {
      print('智能转码失败: $e');
      // 出错时返回原路径
      return videoPath;
    }
  }

  /// 批量智能转码
  /// 只对需要转码的视频进行转码
  static Future<List<String>> smartTranscodeVideos(
      List<String> videoPaths) async {
    List<String> resultPaths = [];

    for (String videoPath in videoPaths) {
      try {
        final resultPath = await smartTranscodeVideo(videoPath);
        resultPaths.add(resultPath);
      } catch (e) {
        print('智能转码失败: $videoPath, $e');
        // 出错时使用原路径
        resultPaths.add(videoPath);
      }
    }

    return resultPaths;
  }

  /// 清理转码后的临时文件
  static Future<void> cleanupTranscodedFile(String filePath) async {
    try {
      if (filePath.contains('transcoded_')) {
        final file = File(filePath);
        if (await file.exists()) {
          await file.delete();
          print('已删除转码临时文件: $filePath');
        }
      }
    } catch (e) {
      print('删除转码文件失败: $e');
    }
  }

  /// 批量清理转码后的临时文件
  static Future<void> cleanupTranscodedFiles(List<String> filePaths) async {
    for (String filePath in filePaths) {
      await cleanupTranscodedFile(filePath);
    }
  }

  /// 将图片转换为2秒长的视频（1080x1920分辨率、H.264编码、AAC音频、30帧）
  /// 返回转换后的视频路径，如果失败则返回空字符串
  static Future<String> convertImageToVideo(String imagePath) async {
    try {
      final tempDir = await getTemporaryDirectory();
      final fileName =
          '${DateTime.now().millisecondsSinceEpoch}.mp4'; // 生成唯一文件名
      final outputPath = '${tempDir.path}/$fileName';

      // 首先获取图片信息
      final probeCommand =
          '-v error -select_streams v:0 -show_entries stream=width,height -of csv=s=x:p=0 "$imagePath"';
      final probeSession = await FFprobeKit.execute(probeCommand);
      final probeDimensions = (await probeSession.getOutput())?.trim() ?? '';
      final dimensions = probeDimensions.split('x');
      final int originalWidth = int.tryParse(dimensions[0] ?? '0') ?? 0;
      final int originalHeight = int.tryParse(dimensions[1] ?? '0') ?? 0;

      // 计算合适的缩放比例
      double scale = 1.0;
      if (originalWidth > 1080 || originalHeight > 1920) {
        scale = math.min(1080 / originalWidth, 1920 / originalHeight);
      }

      final int targetWidth = (originalWidth * scale).round();
      final int targetHeight = (originalHeight * scale).round();

      // 使用FFmpeg创建视频：先缩放图片到合适尺寸，再进行视频转换
      final ffmpegCommand = '-loop 1 -i "$imagePath" '
          '-c:v libx264 -preset medium -crf 23 ' // 使用更好的压缩设置
          '-c:a aac -b:a 128k '
          '-vf "scale=$targetWidth:$targetHeight,pad=1080:1920:(1080-$targetWidth)/2:(1920-$targetHeight)/2:black" ' // 使用padding而不是裁剪
          '-t 2 -r 30 -pix_fmt yuv420p '
          '-color_primaries bt709 -color_trc bt709 -colorspace bt709 '
          '-movflags +faststart ' // 优化视频加载
          '-y "$outputPath"';

      final session = await FFmpegKit.execute(ffmpegCommand);
      final returnCode = await session.getReturnCode();
      final output = await session.getOutput();

      print('FFmpeg命令输出: $output');

      if (returnCode?.isValueSuccess() == true) {
        print('图片转换为视频成功: $outputPath');
        return outputPath; // 返回成功路径
      } else {
        print('图片转换为视频失败，返回码: $returnCode');
        return ''; // 失败返回空字符串
      }
    } catch (e) {
      print('图片转换为视频失败: $e');
      return ''; // 捕获异常
    }
  }

  static Future<String> uploadFile(file) async {
    String video_str = '';
    String timestamp =
        (DateTime.now().millisecondsSinceEpoch ~/ 1000).toString();
    final dio = Dio();
    final formData = FormData.fromMap({
      'file': await MultipartFile.fromFile(
        file,
        filename: '${timestamp}_upload_video.mp4', // 保留原始文件名
      ),
      'other_field': 'value', // 其他表单字段（可选）
    });

    try {
      final response = await dio.post(
        'https://fastcut.chanxuan.com/api/digital/oss/upload?fileName=${timestamp}_upload_video.mp4',
        data: formData,
        onSendProgress: (sent, total) {
          // print('上传进度: ${(sent / total * 100).toStringAsFixed(0)}%');
        },
      );
      video_str = json.decode(response.data)['data'];
      print('上传成功: ${json.decode(response.data)['data']}');
    } catch (e) {
      print('上传失败: $e');
    }
    return video_str;
  }

  static Future<String?> saveVideoToLocal(String sourcePath) async {
    try {
      // 检查源文件是否存在
      final sourceFile = File(sourcePath);
      if (!await sourceFile.exists()) {
        return null;
      }

      // 根据平台选择不同的保存方式
      if (Platform.isIOS || Platform.isMacOS) {
        // iOS/macOS: 保存到相册并返回localIdentifier
        return await saveToGallery(sourcePath);
      } else {
        // Android: 保存到相册并返回localIdentifier或文件路径
        return await saveToGallery(sourcePath);
      }
    } catch (e) {
      print('保存视频失败: $e');
      return null;
    }
  }

  /// 内部方法：执行实际的保存到相册操作（不检查权限）
  static Future<String?> _saveToGalleryInternal(String sourcePath) async {
    try {
      // 保存到相册
      final result = await ImageGallerySaver.saveFile(
        sourcePath,
        isReturnPathOfIOS: true,
      );

      if (result['isSuccess'] == true) {
        Fluttertoast.showToast(
          msg: '视频已保存到相册',
          toastLength: Toast.LENGTH_LONG,
          gravity: ToastGravity.CENTER,
        );
        print('视频保存成功到相册');

        // 返回保存后的资源标识符
        if (Platform.isIOS) {
          // iOS返回localIdentifier
          final localIdentifier = result['filePath'] as String?;
          print('iOS视频localIdentifier: $localIdentifier');
          return localIdentifier;
        } else {
          // Android返回文件路径或使用原路径
          final savedPath = result['filePath'] as String? ?? sourcePath;
          print('Android视频保存路径: $savedPath');
          return savedPath;
        }
      } else {
        Fluttertoast.showToast(
          msg: '保存到相册失败',
          toastLength: Toast.LENGTH_LONG,
          gravity: ToastGravity.CENTER,
        );
        return null;
      }
    } catch (e) {
      print('保存到相册失败: $e');
      Fluttertoast.showToast(
        msg: '保存到相册失败',
        toastLength: Toast.LENGTH_LONG,
        gravity: ToastGravity.CENTER,
      );
      return null;
    }
  }

  /// 处理权限申请和保存操作
  static Future<void> _handlePermissionAndSave(String sourcePath) async {
    try {
      if (Platform.isIOS) {
        // iOS处理照片库权限
        var currentStatus = await Permission.photos.status;
        print('iOS权限当前状态: $currentStatus');
        
        if (currentStatus.isPermanentlyDenied) {
          // 权限被永久拒绝，直接跳转到设置
          Fluttertoast.showToast(
            msg: '请在设置中手动开启照片库权限',
            toastLength: Toast.LENGTH_LONG,
            gravity: ToastGravity.CENTER,
          );
          await openAppSettings();
        } else {
          // 尝试请求权限
          var newStatus = await Permission.photos.request();
          print('iOS权限请求结果: $newStatus');
          
          if (newStatus.isGranted) {
            await _saveToGalleryInternal(sourcePath);
          } else {
            // 权限被拒绝，跳转到设置
            Fluttertoast.showToast(
              msg: '请在设置中手动开启照片库权限',
              toastLength: Toast.LENGTH_LONG,
              gravity: ToastGravity.CENTER,
            );
            await openAppSettings();
          }
        }
      } else if (Platform.isAndroid) {
        // Android根据系统版本处理权限
        int sdkVersion = await _getAndroidSdkVersion();
        print('Android SDK版本: $sdkVersion');
        
        if (sdkVersion >= 33) {
          // Android 13及以上 - 检查并请求照片和视频权限
          var photoStatus = await Permission.photos.status;
          var videoStatus = await Permission.videos.status;
          print('照片权限状态: $photoStatus, 视频权限状态: $videoStatus');
          
          if (photoStatus.isPermanentlyDenied || videoStatus.isPermanentlyDenied) {
            Fluttertoast.showToast(
              msg: '请在设置中手动开启媒体权限',
              toastLength: Toast.LENGTH_LONG,
              gravity: ToastGravity.CENTER,
            );
            await openAppSettings();
          } else {
            var newPhotoStatus = await Permission.photos.request();
            var newVideoStatus = await Permission.videos.request();
            print('权限请求结果 - 照片: $newPhotoStatus, 视频: $newVideoStatus');
            
            if (newPhotoStatus.isGranted && newVideoStatus.isGranted) {
              await _saveToGalleryInternal(sourcePath);
            } else {
              Fluttertoast.showToast(
                msg: '请在设置中手动开启媒体权限',
                toastLength: Toast.LENGTH_LONG,
                gravity: ToastGravity.CENTER,
              );
              await openAppSettings();
            }
          }
        } else if (sdkVersion >= 30) {
          // Android 11-12 - 文件管理权限
          var currentStatus = await Permission.manageExternalStorage.status;
          print('文件管理权限状态: $currentStatus');
          
          if (currentStatus.isPermanentlyDenied) {
            Fluttertoast.showToast(
              msg: '请在设置中手动开启文件管理权限',
              toastLength: Toast.LENGTH_LONG,
              gravity: ToastGravity.CENTER,
            );
            await openAppSettings();
          } else {
            var newStatus = await Permission.manageExternalStorage.request();
            print('文件管理权限请求结果: $newStatus');
            
            if (newStatus.isGranted) {
              await _saveToGalleryInternal(sourcePath);
            } else {
              Fluttertoast.showToast(
                msg: '请在设置中手动开启文件管理权限',
                toastLength: Toast.LENGTH_LONG,
                gravity: ToastGravity.CENTER,
              );
              await openAppSettings();
            }
          }
        } else {
          // Android 10及以下 - 存储权限
          var currentStatus = await Permission.storage.status;
          print('存储权限状态: $currentStatus');
          
          if (currentStatus.isPermanentlyDenied) {
            Fluttertoast.showToast(
              msg: '请在设置中手动开启存储权限',
              toastLength: Toast.LENGTH_LONG,
              gravity: ToastGravity.CENTER,
            );
            await openAppSettings();
          } else {
            var newStatus = await Permission.storage.request();
            print('存储权限请求结果: $newStatus');
            
            if (newStatus.isGranted) {
              await _saveToGalleryInternal(sourcePath);
            } else {
              Fluttertoast.showToast(
                msg: '请在设置中手动开启存储权限',
                toastLength: Toast.LENGTH_LONG,
                gravity: ToastGravity.CENTER,
              );
              await openAppSettings();
            }
          }
        }
      }
    } catch (e) {
      print('权限申请过程出错: $e');
      Fluttertoast.showToast(
        msg: '权限申请失败，请重试',
        toastLength: Toast.LENGTH_LONG,
        gravity: ToastGravity.CENTER,
      );
    }
  }

  static Future<String?> saveToGallery(String sourcePath) async {
    try {
      // 检查权限
      bool hasPermission = await checkAndRequestPermission();
      if (!hasPermission) {
        showGeneralDialog(
          context: commonConfig.getGlobalKey.currentContext!,
          barrierDismissible: true,
          barrierLabel: '',
          transitionDuration: Duration(milliseconds: 300),
          pageBuilder: (context, animation, secondaryAnimation) => Center(
            child: ScaleTransition(
              scale: CurvedAnimation(
                parent: animation,
                curve: Curves.easeOut,
              ),
              child: Container(
                  width: 313,
                  height: 140,
                  padding: EdgeInsets.only(top: 20, left: 20, right: 20),
                  decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12)),
                  child: Column(
                    children: [
                      Container(
                        child: Text('我们将获取系统权限用于保存视频文件,点击确定到设置打开照片访问权限',
                            style: TextStyle(
                                color: Colors.black,
                                decoration: TextDecoration.none,
                                fontSize: 16)),
                      ),
                      SizedBox(height: 25),
                      Row(
                        children: [
                          Expanded(
                              child: GestureDetector(
                                onTap: () {
                                  Navigator.of(context).pop();
                                },
                                child: Container(
                                  height: 40,
                                  child: Center(
                                    child: Text('取消',
                                        style: TextStyle(
                                            color: Colors.black,
                                            decoration: TextDecoration.none,
                                            fontSize: 14)),
                                  ),
                                ),
                              )),
                          Expanded(
                              child: GestureDetector(
                                onTap: () async {
                                  Navigator.of(context).pop();
                                  // 申请权限并处理结果
                                  await _handlePermissionAndSave(sourcePath);
                                },
                                child: Container(
                                  height: 40,
                                  decoration: BoxDecoration(
                                      color: Colors.black,
                                      borderRadius: BorderRadius.circular(40)),
                                  child: Center(
                                    child: Text('确定',
                                        style: TextStyle(
                                            color: Colors.white,
                                            decoration: TextDecoration.none,
                                            fontSize: 14)),
                                  ),
                                ),
                              ))
                        ],
                      )
                    ],
                  )),
            ),
          ),
        );
        return null;
      }
      
      // 调用内部保存方法
      return await _saveToGalleryInternal(sourcePath);
    } catch (e) {
      print('保存到相册失败: $e');
      return null;
    }
  }
}
