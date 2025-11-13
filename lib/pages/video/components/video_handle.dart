import 'package:ffmpeg_kit_flutter/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter/return_code.dart';
import 'package:ffmpeg_kit_flutter/stream_information.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import 'dart:convert';
import 'package:flutter_module/utils/tool/cx_tools.dart';
import 'package:ffmpeg_kit_flutter/ffprobe_kit.dart';
import 'package:flutter_module/services/video.dart';
import 'dart:async'; // Added for Completer and Timer
import 'package:fijkplayer/fijkplayer.dart';
import 'package:flutter_module/utils/track_event.dart';

class VideoHandle {
  /// 用于控制下载和合并的状态
  static bool isCancelled = false;

  /// 将音频添加到视频中
  /// [videoPath] 视频文件路径
  /// [audioPath] 音频文件路径
  /// 返回合并后的视频文件路径  这个是视频和音轨合并，原视频的音轨会被直接替换
  static Future<String> addAudioToVideoReplaceAudio(String videoPath, String audioPath) async {
    try {
      // 获取临时目录用于存储处理后的文件
      final directory = await getTemporaryDirectory();
      final outputPath = '${directory.path}/final_video_${DateTime.now().millisecondsSinceEpoch}.mp4';

      print('开始合并音频到视频...');
      print('视频路径: $videoPath');
      print('音频路径: $audioPath');

      // 使用FFmpeg命令合并音频和视频
      // -y: 覆盖输出文件
      // -i: 输入文件
      // -c:v copy: 复制视频流而不重新编码
      // -map 0:v:0: 从第一个输入文件选择第一个视频流
      // -map 1:a:0: 从第二个输入文件选择第一个音频流
      final session = await FFmpegKit.execute(
          '-y -i $videoPath -i $audioPath -c:v copy -map 0:v:0 -map 1:a:0 $outputPath'
      );

      // 获取返回码
      final ReturnCode? returnCode = await session.getReturnCode();

      // 检查处理结果
      if (returnCode?.isValueSuccess() ?? false) {
        print('音频合并成功: $outputPath');
        return outputPath;
      } else {
        final String? failStackTrace = await session.getFailStackTrace();
        throw Exception('音频合并失败: $failStackTrace');
      }
    } catch (e) {
      print('音频合并过程中发生错误: $e');
      rethrow;
    }
  }

  /// 判断视频是否有音轨
  static Future<bool> videoHasAudio(String videoPath) async {
    try {
      final infoSession = await FFprobeKit.getMediaInformation(videoPath);
      final info = infoSession.getMediaInformation();
      if (info == null) return false;
      final streams = info.getStreams();
      // 检查是否有音频流
      return streams.any((s) => s.getType() == 'audio');
    } catch (e) {
      print('检查视频音轨时发生错误: $e');
      return false;
    }
  }

  /// 将音频添加到视频中（支持音轨叠加或直接添加）
  /// [videoPath] 视频文件路径
  /// [audioPath] 音频文件路径
  /// 返回合成后的视频文件路径 这个是叠加视频音轨的方法，原视频的音轨不会没
  static Future<String> addAudioToVideo(String videoPath, String audioPath) async {
    try {
      final directory = await getTemporaryDirectory();
      final outputPath = '${directory.path}/final_video_${DateTime.now().millisecondsSinceEpoch}.mp4';

      // 检查文件是否存在
      final videoFile = File(videoPath);
      final audioFile = File(audioPath);
      print('视频存在: ${await videoFile.exists()}');
      print('音频存在: ${await audioFile.exists()}');

      print('开始叠加音频到视频...');
      print('视频路径: $videoPath');
      print('音频路径: $audioPath');

      // 判断视频是否有音轨
      final hasAudio = await videoHasAudio(videoPath);
      String ffmpegCmd;
      if (hasAudio) {
        // 视频有音轨，混合音轨，输出时长以视频为准
        ffmpegCmd = '-y -i $videoPath -i $audioPath -filter_complex "[0:a][1:a]amix=inputs=2:duration=longest[aout]" -map 0:v -map "[aout]" -c:v copy -shortest $outputPath';
      } else {
        // 视频无音轨，直接添加音轨，输出时长以视频为准
        ffmpegCmd = '-y -i $videoPath -i $audioPath -c:v copy -map 0:v:0 -map 1:a:0 -shortest $outputPath';
      }

      print('FFmpeg命令: $ffmpegCmd');
      final session = await FFmpegKit.execute(ffmpegCmd);

      // 打印FFmpeg日志
      // final logs = await session.getAllLogs();
      // for (var log in logs) {
      //   print('FFmpeg日志: ${log.getMessage()}');
      // }

      final ReturnCode? returnCode = await session.getReturnCode();

      if (returnCode?.isValueSuccess() ?? false) {
        print('音频叠加成功: $outputPath');
        return outputPath;
      } else {
        final String? failStackTrace = await session.getFailStackTrace();
        print('FFmpeg失败堆栈: $failStackTrace');
        throw Exception('音频叠加失败: $failStackTrace');
      }
    } catch (e) {
      print('音频叠加过程中发生错误: $e');
      rethrow;
    }
  }

  // 直接合成视频 （不校验时长版本）
  static Future<String> mergeDirectVideo(
    List<dynamic> videoList, {
    bool isupload = true,
    void Function(String filename, double progress)? onDownloadProgress,
    void Function(String filename, String filePath)? onFileCompleted,
    void Function(double totalProgress, int completedCount, int totalCount)? onTotalProgressUpdate,
  }) async {
    try {
      // 重置取消状态
      isCancelled = false;

      List<String> arrPath = [];
      if (isupload) {
        arrPath = await downFile(videoList, onDownloadProgress, onFileCompleted, onTotalProgressUpdate);
      } else {
        arrPath = List<String>.from(videoList);
      }


      // 检查是否已取消或下载失败
      if (isCancelled || arrPath.isEmpty) {
        print('视频合并已取消或下载失败');
        return '';
      }

      // 创建文件列表
      final directory = await getTemporaryDirectory();
      final txtPath = '${directory.path}/videos.txt';
      final txtFile = File(txtPath);
      String fileContent = '';
      for (String path in arrPath) {
        fileContent += "file '$path'\n";
      }
      await txtFile.writeAsString(fileContent);

      // 检查是否已取消
      if (isCancelled) {
        print('视频合并已取消');
        return '';
      }

      // 合并视频
      final outputPath = '${directory.path}/merged_video.mp4';
      
      // 合并视频
      // 使用-an参数忽略音频流，只合并视频流
      final ffmpegCmd = '-f concat -safe 0 -i $txtPath -c:v copy -an -y $outputPath';
      print('执行FFmpeg命令: $ffmpegCmd');
      
      final session = await FFmpegKit.execute(ffmpegCmd);
      
      // 获取并打印FFmpeg执行日志
      final logs = await session.getAllLogs();
      for (final log in logs) {
        print('FFmpeg日志: ${log.getMessage()}');
      }
      
      // 如果执行失败，打印错误堆栈
      final returnCode = await session.getReturnCode();
      if (!(returnCode?.isValueSuccess() ?? false)) {
        final failStackTrace = await session.getFailStackTrace();
        print('FFmpeg执行失败，错误堆栈：$failStackTrace');
      }

      if (returnCode?.isValueSuccess() ?? false) {
        print('视频合并完成: ${outputPath}');
        return outputPath;
      }
      return '';
    } catch (e) {
      print('下载或处理过程中发生错误: $e');
      // 这里可以添加错误提示UI
    }
    return '';
  }

    // 合成视频（多则截取，少则轮询，根据音轨来判断）
  static Future<String> mergeVideo(
    List<dynamic> videoList, 
    String audioPath, 
    double audioVideoDuration, 
    bool isSoundOn, {
    void Function(int totalCount, List<String> fileNames)? onDownloadStart,
    void Function(String filename, double progress)? onDownloadProgress,
    void Function(String filename, String filePath)? onFileCompleted,
    void Function(double totalProgress, int completedCount, int totalCount)? onTotalProgressUpdate,
  }) async {
    try {
      print('开始处理视频列表，音频时长: ${audioVideoDuration}秒');
      print('原始视频列表数量: ${videoList.length}');
      
      // 第一步：计算原始视频列表的总时长
      double totalVideoDuration = 0.0;
      for (var video in videoList) {
        double videoDuration = (video['video_duration'] ?? 0.0).toDouble();
        totalVideoDuration += videoDuration;
        print('视频时长: ${videoDuration}秒');
      }
      print('原始视频总时长: ${totalVideoDuration}秒');
      
      // 第二步：处理视频列表 - 轮播或截取
      List<Map<String, dynamic>> processedVideoList = [];
      
      if (totalVideoDuration < audioVideoDuration) {
        // 视频总时长少于音频时长，需要轮播
        print('视频总时长不足，开始轮播视频列表');
        double currentDuration = 0.0;
        int cycleCount = 0;
        
        while (currentDuration < audioVideoDuration) {
          for (int i = 0; i < videoList.length; i++) {
            var video = videoList[i];
            double videoDuration = (video['video_duration'] ?? 0.0).toDouble();
            
            // 检查添加这个视频后是否会超过音频时长
            // 添加完整视频
            processedVideoList.add(video);
            currentDuration += videoDuration;
            print('轮播第${cycleCount + 1}轮，添加视频${i + 1}，当前总时长: ${currentDuration}秒');
            
            // 如果总时长已经超过音频时长，就退出循环
            if (currentDuration >= audioVideoDuration) {
              break;
            }
          }
          cycleCount++;
          
          // 防止无限循环
          if (cycleCount > 100) {
            print('警告：轮播次数过多，强制退出');
            break;
          }
        }
      } else {
        // 视频总时长在合理范围内，直接使用原始列表
        print('视频总时长在合理范围内，使用原始视频列表');
        processedVideoList = List.from(videoList);
      }
      
      print('处理后的视频列表数量: ${processedVideoList.length}');
      double finalDuration = 0.0;
      for (var video in processedVideoList) {
        finalDuration += (video['video_duration'] ?? 0.0).toDouble();
      }
      print('处理后视频总时长: ${finalDuration}秒');

      // 在开始下载前，通知外部实际要下载的文件列表
      if (onDownloadStart != null) {
        List<String> fileNames = processedVideoList.map((video) => '${video['video_id']}.mp4').toList().cast<String>();
        onDownloadStart(processedVideoList.length, fileNames);
      }

      // 第三步：下载处理后的视频列表
      final arrPath = await downFile(processedVideoList, onDownloadProgress, onFileCompleted, onTotalProgressUpdate);
      
      // 第四步：创建文件列表，处理截取的视频
      final directory = await getTemporaryDirectory();
      final txtPath = '${directory.path}/videos.txt';
      final txtFile = File(txtPath);
      String fileContent = '';
      
      for (int i = 0; i < arrPath.length; i++) {
        String path = arrPath[i];
        var video = processedVideoList[i];
        
        if (video['_is_truncated'] == true) {
          // 对于截取的视频，使用FFmpeg的duration参数
          double truncateDuration = video['_truncate_duration'] ?? 0.0;
          fileContent += "file '$path'\n";
          fileContent += "duration $truncateDuration\n";
          print('添加截取视频: $path，时长: ${truncateDuration}秒');
        } else {
          fileContent += "file '$path'\n";
          print('添加完整视频: $path');
        }
      }
      
      await txtFile.writeAsString(fileContent);

      // 第五步：合并视频
      final outputPath = '${directory.path}/merged_video.mp4';
      // 使用-t参数限制输出视频的时长为音轨时长
      print('开始执行FFmpeg合并命令...');
      // 增加分析时长和探测大小，并设置音频参数
      // 尝试方案1：只合并视频流，忽略音频流
      final ffmpegCmd = '-f concat -safe 0 -analyzeduration 100M -probesize 100M -i $txtPath -c:v copy -an -t $audioVideoDuration -y $outputPath';
      
      // 如果第一个方案失败，我们可以尝试方案2：
      // final ffmpegCmd = '-f concat -safe 0 -analyzeduration 100M -probesize 100M -i $txtPath -c:v copy -bsf:a aac_adtstoasc -c:a copy -t $audioVideoDuration -y $outputPath';
      print('FFmpeg命令: $ffmpegCmd');
      
      final session = await FFmpegKit.execute(ffmpegCmd);
      
      // 获取并打印FFmpeg执行日志
      final logs = await session.getAllLogs();
      for (final log in logs) {
        print('FFmpeg日志: ${log.getMessage()}');
      }
      
      // 如果执行失败，打印错误堆栈
      final returnCode = await session.getReturnCode();
      if (!(returnCode?.isValueSuccess() ?? false)) {
        final failStackTrace = await session.getFailStackTrace();
        print('FFmpeg执行失败，错误堆栈：$failStackTrace');
      }

      if (returnCode?.isValueSuccess() ?? false) {
        print('视频合并完成: ${outputPath}');

        try {
          String finalVideoPath;
          if (!isSoundOn) {
            // 如果isSoundOn为false，使用替换音轨的方法
            finalVideoPath = await addAudioToVideoReplaceAudio(outputPath, audioPath);
          } else {
            // 如果isSoundOn为true，使用叠加音轨的方法
            finalVideoPath = await addAudioToVideo(outputPath, audioPath);
          }
          return finalVideoPath;
        } catch (e) {
          print('音频合并失败: $e');
          // 这里可以添加错误处理逻辑
        }
      }
      return '';
    } catch (e) {
      print('音频合并过程中发生错误: $e');
      rethrow;
    }
  }

  /// 合并两个视频，保留第一个视频画面，第二个视频只取音轨合成到第一个视频上
  /// [videoPath1] 第一个视频（保留画面）
  /// [videoPath2] 第二个视频（只取音轨）
  /// [mixAudio] 是否叠加音轨，true为叠加，false为替换（默认false）
  /// 返回合成后的视频文件路径
  static Future<String> mergeVideoWithSecondAudio(String videoPath1, String videoPath2, {bool mixAudio = false}) async {
    try {
      print('开始合并两个视频：第一个视频保留画面，第二个视频只取音轨');
      print('第一个视频路径: $videoPath1');
      print('第二个视频路径: $videoPath2');
      // 1. 检查文件是否存在
      final videoFile1 = File(videoPath1);
      final videoFile2 = File(videoPath2);
      final exists1 = await videoFile1.exists();
      final exists2 = await videoFile2.exists();
      if (!exists1 || !exists2) {
        throw Exception('输入视频文件不存在');
      }
      
      // 2. 检查第二个视频是否有音轨
      print('检查第二个视频是否有音轨...');
      final probeSession = await FFprobeKit.execute('-i $videoPath2 -show_streams -select_streams a -loglevel error');
      final output = await probeSession.getOutput();
      if (output == null || output.isEmpty) {
        print('第二个视频没有音轨，直接返回第一个视频');
        return videoPath1;
      }
      
      // 3. 提取第二个视频的音轨
      final directory = await getTemporaryDirectory();
      final audio2Path = '${directory.path}/audio_from_video2_${DateTime.now().millisecondsSinceEpoch}.aac';
      print('开始提取第二个视频的音轨...');
      final extractSession = await FFmpegKit.execute(
        '-y -i $videoPath2 -vn -acodec copy $audio2Path'
      );
      final extractReturnCode = await extractSession.getReturnCode();
      if (!(extractReturnCode?.isValueSuccess() ?? false)) {
        final String? failStackTrace = await extractSession.getFailStackTrace();
        throw Exception('提取第二个视频音轨失败: $failStackTrace');
      }
      print('音轨提取成功: $audio2Path');
      // 3. 合成音轨到第一个视频
      String resultPath = '';
      if (mixAudio) {
        // 叠加音轨
        print('叠加音轨到第一个视频...');
        resultPath = await addAudioToVideo(videoPath1, audio2Path);
      } else {
        // 替换音轨
        print('替换第一个视频音轨...');
        resultPath = await addAudioToVideoReplaceAudio(videoPath1, audio2Path);
      }
      print('合成完成，输出文件: $resultPath');
      return resultPath;
    } catch (e) {
      TrackEvent.report('FailResult', 'View', 'exportVideo', {
        'content': 'mergeVideoWithSecondAudio 处理过程中发生错误: $e',
        'title': 'mergeVideoWithSecondAudio导出合并音频异常',
        'videoPath1': videoPath1,
        'videoPath2': videoPath2
      }, '{}');
      print('mergeVideoWithSecondAudio 处理过程中发生错误: $e');
      rethrow;
    }
  }

  /// 用音频列表合成新音轨并替换视频原有音轨
  /// [videoPath] 视频文件路径
  /// [audioPaths] 音频文件路径列表
  /// 返回合成后的视频文件路径
  static Future<String> replaceVideoAudioWithAudioList(String videoPath, List<String> audioPaths) async {
    try {
      print('audioPaths: $audioPaths');
      // 检查 videoPath 文件是否存在且有效
      final videoFile = File(videoPath);
      final videoExists = await videoFile.exists();
      final videoLength = videoExists ? await videoFile.length() : 0;
      print('videoPath: $videoPath, exists: $videoExists, size: $videoLength 字节');
      for (String path in audioPaths) {
        final audioFile = File(path);
        final audioExists = await audioFile.exists();
        final audioLength = audioExists ? await audioFile.length() : 0;
        print('audioPath: $path, exists: $audioExists, size: $audioLength 字节');
      }

      if (!videoExists || audioPaths.isEmpty) {
        throw Exception('视频文件不存在或音频列表为空');
      }

      // 1. 先去除视频音轨，得到无声视频
      final directory = await getTemporaryDirectory();
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      String currentVideoPath = '${directory.path}/video_no_audio_$timestamp.mp4';
      print('开始去除视频原有音轨...');
      final removeAudioSession = await FFmpegKit.execute(
        "-i $videoPath -an -c:v copy -y $currentVideoPath"
      );
      final removeAudioReturnCode = await removeAudioSession.getReturnCode();
      if (!(removeAudioReturnCode?.isValueSuccess() ?? false)) {
        final String? failStackTrace = await removeAudioSession.getFailStackTrace();
        throw Exception('去除视频音轨失败: $failStackTrace');
      }
      print('去除音轨成功: $currentVideoPath');

      // 2. 轮询音轨列表，每次用FFmpeg将音轨与当前视频合成（覆盖音轨）
      for (int i = 0; i < audioPaths.length; i++) {
        try {
          // 调用 addAudioToVideo，将当前视频和第i个音轨合成
          final videoUrl = await addAudioToVideo(currentVideoPath, audioPaths[i]);
          print('第 ${i + 1} 次音轨叠加完成，新视频路径: $videoUrl');
          // 用新生成的视频路径作为下一轮的输入，实现多音轨叠加
          currentVideoPath = videoUrl;
        } catch (e) {
          print('第 ${i + 1} 次音轨叠加失败: $e');
          // 这里可以选择继续叠加后续音轨，或者直接抛出异常终止流程
          rethrow;
        }
      }

      print('全部音轨叠加完成，最终视频: $currentVideoPath');
      return currentVideoPath;
    } catch (e) {
      print('replaceVideoAudioWithAudioList 处理过程中发生错误: $e');
      rethrow;
    }
  }

  /// 在视频的随机位置叠加一个短音频（如叮声），保留原视频音轨
  /// [videoPath] 视频文件路径
  /// [dingAudioPath] 叮声音频文件路径（2-3秒）
  /// 返回叠加后的视频文件路径
  static Future<String> addDingAudioAtRandomPosition(String videoPath, String dingAudioPath) async {
    try {
      print('开始在视频随机位置叠加叮声音频...');
      print('视频路径: $videoPath');
      print('叮声音频路径: $dingAudioPath');

      // 1. 获取视频时长
      final videoInfoSession = await FFprobeKit.getMediaInformation(videoPath);
      final videoInfo = videoInfoSession.getMediaInformation();
      if (videoInfo == null) throw Exception('无法获取视频信息');
      final videoDurationStr = videoInfo.getDuration();
      if (videoDurationStr == null) throw Exception('无法获取视频时长');
      final videoDuration = double.tryParse(videoDurationStr) ?? 0.0;
      print('视频时长: $videoDuration 秒');

      // 2. 获取叮声音频时长
      final dingInfoSession = await FFprobeKit.getMediaInformation(dingAudioPath);
      final dingInfo = dingInfoSession.getMediaInformation();
      if (dingInfo == null) throw Exception('无法获取叮声音频信息');
      final dingDurationStr = dingInfo.getDuration();
      if (dingDurationStr == null) throw Exception('无法获取叮声音频时长');
      final dingDuration = double.tryParse(dingDurationStr) ?? 0.0;
      print('叮声音频时长: $dingDuration 秒');

      if (videoDuration <= 0 || dingDuration <= 0) {
        throw Exception('视频或叮声音频时长无效');
      }
      if (videoDuration <= dingDuration) {
        throw Exception('视频时长必须大于叮声音频时长');
      }

      // 3. 随机生成插入时间点（单位毫秒，adelay参数要求毫秒）
      final maxStart = videoDuration - dingDuration;
      final random = DateTime.now().millisecondsSinceEpoch;
      final insertTimeSec = (random % (maxStart * 1000)).toDouble() / 1000.0;
      final insertTimeMs = (insertTimeSec * 1000).toInt();
      print('随机插入时间点: $insertTimeSec 秒（$insertTimeMs 毫秒）');

      // 4. 构造FFmpeg命令
      // - 首先延迟叮声音频到指定时间点（adelay）
      // - 然后amix混合原视频音轨和延迟后的叮声音轨
      // - 保持视频流不变
      final directory = await getTemporaryDirectory();
      final outputPath = '${directory.path}/video_with_ding_${DateTime.now().millisecondsSinceEpoch}.mp4';
      // adelay=xxx|xxx 代表所有声道都延迟xxx毫秒
      final adelayParam = '${insertTimeMs}|${insertTimeMs}';
      final ffmpegCmd =
        '-y -i $videoPath -i $dingAudioPath -filter_complex "[1:a]adelay=$adelayParam[a1];[0:a][a1]amix=inputs=2:duration=first[aout]" -map 0:v -map "[aout]" -c:v copy -shortest $outputPath';
      print('FFmpeg命令: $ffmpegCmd');

      final session = await FFmpegKit.execute(ffmpegCmd);
      final ReturnCode? returnCode = await session.getReturnCode();
      if (returnCode?.isValueSuccess() ?? false) {
        print('叮声音频叠加成功: $outputPath');
        return outputPath;
      } else {
        final String? failStackTrace = await session.getFailStackTrace();
        print('FFmpeg失败堆栈: $failStackTrace');
        throw Exception('叮声音频叠加失败: $failStackTrace');
      }
    } catch (e) {
      print('addDingAudioAtRandomPosition 处理过程中发生错误: $e');
      rethrow;
    }
  }

  /// 移除视频的音频轨道
  /// [videoPath] 视频文件路径
  /// 返回静音后的视频文件路径
  static Future<String> muteVideo(String videoPath) async {
    try {
      final directory = await getTemporaryDirectory();
      final outputPath = '${directory.path}/muted_video_${DateTime.now().millisecondsSinceEpoch}.mp4';

      print('开始移除视频音频...');
      print('视频路径: $videoPath');

      // 使用FFmpeg命令移除音频
      // -an: 移除所有音频流
      final session = await FFmpegKit.execute(
          '-y -i $videoPath -c:v copy -an $outputPath'
      );

      // 获取返回码
      final ReturnCode? returnCode = await session.getReturnCode();

      // 检查处理结果
      if (returnCode?.isValueSuccess() ?? false) {
        print('音频移除成功: $outputPath');
        return outputPath;
      } else {
        final String? failStackTrace = await session.getFailStackTrace();
        throw Exception('音频移除失败: $failStackTrace');
      }
    } catch (e) {
      print('音频移除过程中发生错误: $e');
      rethrow;
    }
  }

  /// 保险包装器：保证下载任务无论如何都resolve，防止卡住
  static Future<String> safeDownloadToLocal(String url, String filename, {
    Function(double)? onProgress,
    Function(dynamic)? onError,
    int timeoutSeconds = 30,
  }) async {
    final completer = Completer<String>();
    bool isCompleted = false;
    HttpClient? client;
    IOSink? fileSink;
    File? tempFile;
    Timer? timer;

    Future<void> cleanup() async {
      timer?.cancel();
      try {
        await fileSink?.flush();
        await fileSink?.close();
      } catch (e) {
        print('关闭文件流失败: $e');
      }
      client?.close();
      // 如果下载被取消，删除临时文件
      if (isCancelled && tempFile != null) {
        try {
          if (tempFile.existsSync()) {
            tempFile.deleteSync();
          }
        } catch (e) {
          print('删除临时文件失败: $e');
        }
      }
    }

    try {
            // 启动总超时定时器
      timer = Timer(Duration(seconds: timeoutSeconds), () {
          if (!isCompleted) {
            isCompleted = true;
            print('下载超时: $filename');
            cleanup().then((_) {
              completer.complete('');
            });
          }
      });

      // 获取临时目录
      final directory = await getTemporaryDirectory();
      tempFile = File('${directory.path}/$filename');
      
      // 创建HttpClient
      client = HttpClient();
      final request = await client.getUrl(Uri.parse(url));
      final response = await request.close();
      
      if (response.statusCode != 200) {
        throw Exception('HTTP ${response.statusCode}');
      }

      // 获取文件总大小
      final totalBytes = response.contentLength;
      int receivedBytes = 0;

      // 打开文件流
      fileSink = tempFile.openWrite();

            // 创建一个StreamSubscription来处理响应数据
      StreamSubscription<List<int>>? subscription;
      
      void cancelDownload() {
        subscription?.cancel();
        cleanup().then((_) {
          completer.complete('');
        });
      }

      subscription = response.listen(
        (List<int> chunk) {
          // 检查是否已取消
          if (isCancelled) {
            if (!isCompleted) {
              isCompleted = true;
              print('下载已取消: $filename');
              cancelDownload();
              return;
            }
            return;
          }

          // 写入数据
          if (!isCompleted) {
            try {
              fileSink!.add(chunk);
              receivedBytes += chunk.length;

              // 计算进度
              if (totalBytes > 0 && onProgress != null) {
                final progress = receivedBytes / totalBytes;
                onProgress(progress);
              }
            } catch (e) {
              print('写入数据失败: $e');
              cancelDownload();
            }
          }
        },
        onDone: () {
          if (!isCompleted) {
            isCompleted = true;
            cleanup().then((_) {
              if (!isCancelled) {
                completer.complete(tempFile!.path);
              } else {
                completer.complete('');
              }
            });
          }
        },
        onError: (error) {
          if (!isCompleted) {
            isCompleted = true;
            print('下载错误 $filename: $error');
            cleanup().then((_) {
              completer.complete('');
            });
          }
          if (onError != null) onError(error);
        },
        cancelOnError: true,
      );

      return await completer.future;
    } catch (e) {
      print('safeDownloadToLocal异常: $e');
      await cleanup();
      return '';
    }
  }

  // 流式批量下载素材（使用保险包装器和并发控制）
  static Future<List<String>> downFile(
    List<dynamic> arr, [
    void Function(String filename, double progress)? onDownloadProgress,
    void Function(String filename, String filePath)? onFileCompleted,
    void Function(double totalProgress, int completedCount, int totalCount)? onTotalProgressUpdate,
  ]) async {
    try {
      // 重置取消状态
      isCancelled = false;
      
      List<String> resultPaths = [];
      // 使用索引作为key，避免轮播导致的重复video_id问题
      Map<int, double> downloadProgress = {};
      print('准备开始批量下载，共${arr.length}个文件');
      
      // 初始化所有文件的下载进度为0（使用索引作为key）
      for (int i = 0; i < arr.length; i++) {
        downloadProgress[i] = 0.0;
      }

      // 并发控制：最多同时下载10个文件
      final int maxConcurrent = 10;
      int currentIndex = 0;
      int completedCount = 0;
      int lastProgressPrint = 0;
      
      // 创建一个工作函数来处理单个下载
      Future<void> processDownload() async {
        while (currentIndex < arr.length && !isCancelled) {
          final int i = currentIndex++;
          
          String filename = '${arr[i]['video_id']}.mp4';
          String url = arr[i]['video_url'];

          // 如果不是http开头的URL，直接返回路径
          if (!url.toLowerCase().startsWith('http')) {
            print('URL不是http开头，直接使用本地路径: $url');
            synchronized(() {
              resultPaths.add(url);
              completedCount++;
              downloadProgress[i] = 1.0;  // 使用索引
            });
            
            // 计算并回调总进度
            double totalProgress = downloadProgress.values.fold(0.0, (a, b) => a + b) / arr.length;
            onTotalProgressUpdate?.call(totalProgress, completedCount, arr.length);
            
            // 调用文件完成回调
            onFileCompleted?.call(filename, url);
            continue;
          }
          
          // 使用更长的超时时间
          final String path = await safeDownloadToLocal(
            url,
            filename,
            onProgress: (progress) {
              // 检查是否已取消
              if (isCancelled) return;
              
              downloadProgress[i] = progress;  // 使用索引
              
              // 调用外部回调
              onDownloadProgress?.call(filename, progress);
              
              // 计算并回调总进度：所有索引的进度之和 / 总数量
              double totalProgress = downloadProgress.values.fold(0.0, (a, b) => a + b) / arr.length;
              int currentCompletedCount = downloadProgress.values.where((p) => p >= 0.99).length;
              onTotalProgressUpdate?.call(totalProgress, currentCompletedCount, arr.length);
              
              // 限制进度打印频率，每完成10%或当前值为100%时打印
              int currentProgress = (progress * 100).round();
              if (currentProgress % 10 == 0 && currentProgress != lastProgressPrint) {
                lastProgressPrint = currentProgress;
                print('文件${i+1}/${arr.length} 进度: ${currentProgress}%, 总进度: ${(totalProgress * 100).toStringAsFixed(2)}%');
              }
            },
            onError: (error) {
              print('下载错误 $filename: $error');
            },
            timeoutSeconds: 60, // 增加超时时间
          );
          
          if (path.isNotEmpty) {
            synchronized(() {
              resultPaths.add(path);
              completedCount++;
            });
            print('完成下载 $filename (${completedCount}/${arr.length})');
            
            // 调用文件完成回调
            onFileCompleted?.call(filename, path);
          }
        }
      }

      // 启动多个并行工作器，但限制最大并发数
      List<Future<void>> workers = [];
      for (int i = 0; i < maxConcurrent && i < arr.length; i++) {
        workers.add(processDownload());
      }
      
      // 等待所有工作器完成
      await Future.wait(workers);
      
      print('所有文件下载完成: 成功下载 ${resultPaths.length}/${arr.length} 个文件');
      return resultPaths;
    } catch (e) {
      print('downFile 批量下载发生异常: $e');
    }
    return [];
  }
  
  // 线程安全的方式执行代码块
  static void synchronized(void Function() fn) {
    fn();
  }

  // 单个音频下载，名称每次都是用最新的
  static Future<String> downOneAudioFile(String url, String fileName) async {

    final newUrl = await streamDownloadToLocal(
        url,
        fileName != '' ? fileName : '${DateTime.now().millisecondsSinceEpoch}_TTS.mp3',
        onProgress: (progress) {
          print('音频下载进度: ${(progress * 100).toStringAsFixed(2)}%');
        },
        onError: (error) {
          print('音频下载错误: $error');
        }
    );

    await Future.delayed(Duration(seconds: 1));

    return newUrl;
  }

  // 自由剪辑loading页合并视频逻辑
  static freeClipsVideo(
    videoParams, {
    void Function(int totalCount, List<String> fileNames)? onDownloadStart,
    void Function(String filename, double progress)? onDownloadProgress,
    void Function(String filename, String filePath)? onFileCompleted,
    void Function(double totalProgress, int completedCount, int totalCount)? onTotalProgressUpdate,
  }) async {
    try {
      final params = jsonDecode(videoParams);
      final res = await getTTs(params['sayContent'], params['voiceContent']['id']);
      final audioUrl = await downOneAudioFile(res['voiceUrl'], '');
      
      // 获取音频文件时长
      final audioDuration = await getAudioDuration(audioUrl);
      print('音频文件路径: $audioUrl');
      print('音频时长: ${audioDuration}秒');

      // 将音频时长传递给mergeVideo方法，并传递进度回调
      String videoUrl = '';
      String bgmUrl = '';
      videoUrl = await mergeVideo(
        params['material'], 
        audioUrl, 
        audioDuration, 
        params['isSoundOn'],
        onDownloadStart: onDownloadStart,
        onDownloadProgress: onDownloadProgress,
        onFileCompleted: onFileCompleted,
        onTotalProgressUpdate: onTotalProgressUpdate,
      );

      // if (params['isSoundOn']) {
      //   videoUrl = await muteVideo(videoUrl);
      // }

      if (params['bgmContent']?.containsKey('oss_url') ?? false) {
        bgmUrl = await downOneAudioFile(params['bgmContent']['oss_url'], 'ossBgm_${params['bgmContent']['id']}.wav');
        videoUrl = await addAudioToVideo(videoUrl, bgmUrl);
      }


      print('videoUrl------:${videoUrl}');
      return {
        'videoUrl': videoUrl,
        'audioUrl': audioUrl,
        'voiceUrl': audioUrl,
        'bgmUrl': bgmUrl,
        'srtUrl': res['srtUrl']
      };
    } catch (e) {
      print('freeClipsVideo处理过程中发生错误: $e');
      rethrow;
    }
  }

  static getTTs(allText, voice_id) async {
    final res = await createTTs({
      'text': allText,
      'voice_id': voice_id
    });
    res as Map;
    final s = await lunXunApi(res['data']['task_id']);
    final a = await getAlignmentSrt({
      'task_id': res['data']['task_id'].toString()
    });
    a as Map;
    return {
      'voiceUrl': s,
      'srtUrl': a['data']['subtitle_srt_url']
    };
  }

  static Future<String> lunXunApi(task_id) async {
    final res = await getTaskTTs({
      'task_id': task_id
    });
    res as Map;
    if (res['data'].isNotEmpty) {
      return res['data'][0];
    } else {
      await lunXunApi(task_id);
    }
    return '';
  }

  /// 获取音频文件时长
  /// [audioPath] 音频文件路径
  /// 返回音频时长（秒）
  static Future<double> getAudioDuration(String audioPath) async {
    try {
      print('开始获取音频文件时长: $audioPath');
      
      // 检查文件是否存在
      final audioFile = File(audioPath);
      final exists = await audioFile.exists();
      if (!exists) {
        print('音频文件不存在: $audioPath');
        return 0.0;
      }
      
      final infoSession = await FFprobeKit.getMediaInformation(audioPath);
      final info = infoSession.getMediaInformation();
      if (info == null) {
        print('无法获取音频文件信息');
        return 0.0;
      }
      
      final durationStr = info.getDuration();
      if (durationStr == null) {
        print('无法获取音频时长信息');
        return 0.0;
      }
      
      final duration = double.tryParse(durationStr) ?? 0.0;
      print('音频文件时长: ${duration}秒');
      return duration;
    } catch (e) {
      print('获取音频时长时发生错误: $e');
      return 0.0;
    }
  }

  /// 对视频应用LUT滤镜效果
  /// [videoPath] 视频文件路径
  /// [lutPath] LUT文件路径
  /// 返回处理后的视频文件路径
  static Future<String> applyLUTFilter(String videoPath, String lutPath) async {
    try {
      print('开始应用LUT滤镜...');
      print('视频路径: $videoPath');
      print('LUT路径: $lutPath');

      // 检查文件是否存在
      final videoFile = File(videoPath);
      final lutFile = File(lutPath);
      final videoExists = await videoFile.exists();
      final lutExists = await lutFile.exists();

      if (!videoExists || !lutExists) {
        throw Exception('视频文件或LUT文件不存在');
      }

      final directory = await getTemporaryDirectory();
      final outputPath = '${directory.path}/lut_video_${DateTime.now().millisecondsSinceEpoch}.mp4';
      
      // 检查文件大小
      final videoSize = await videoFile.length();
      final lutSize = await lutFile.length();
      print('视频文件大小: ${videoSize} 字节');
      print('LUT文件大小: ${lutSize} 字节');

      // FFmpeg命令：应用LUT滤镜
      final command = '-i "$videoPath" -vf "lut3d=$lutPath" -c:v libx264 -preset ultrafast -crf 28 -c:a copy -y "$outputPath"';
      
      print('执行FFmpeg命令: $command');
      final session = await FFmpegKit.execute(command);
      
      // 获取所有日志
      final logs = await session.getAllLogs();
      for (final log in logs) {
        print('FFmpeg日志: ${log.getMessage()}');
      }
      
      final returnCode = await session.getReturnCode();
      print('FFmpeg返回码: ${returnCode?.getValue() ?? "未知"}');
      
      if (returnCode?.isValueSuccess() ?? false) {
        // 检查输出文件是否生成
        final outputFile = File(outputPath);
        final outputExists = await outputFile.exists();
        final outputSize = outputExists ? await outputFile.length() : 0;
        print('输出文件是否存在: $outputExists');
        print('输出文件大小: $outputSize 字节');
        
        if (outputExists && outputSize > 0) {
          print('LUT滤镜应用成功: $outputPath');
          return outputPath;
        } else {
          throw Exception('输出文件无效或为空');
        }
      } else {
        final String? failStackTrace = await session.getFailStackTrace();
        throw Exception('应用LUT滤镜失败: $failStackTrace');
      }
    } catch (e) {
      print('应用LUT滤镜过程中发生错误: $e');
      rethrow;
    }
  }

  /// 将视频转码为1080x1920标准尺寸
  /// [videoPath] 视频文件路径
  /// 返回转码后的视频文件路径
  static Future<String> cropVideoTo9x16(String videoPath) async {
    try {
      print('开始转码视频为1080x1920标准尺寸，路径: $videoPath');

      // 如果视频已是1080x1920，直接返回原视频路径
      try {
        final infoSession = await FFprobeKit.getMediaInformation(videoPath);
        final info = infoSession.getMediaInformation();
        final streams = info?.getStreams();
        if (streams != null && streams.isNotEmpty) {
          StreamInformation? videoStream;
          try {
            videoStream = streams.firstWhere((s) => s.getType() == 'video');
          } catch (_) {
            videoStream = null;
          }
          final int? width = videoStream?.getWidth();
          final int? height = videoStream?.getHeight();
          if (width == 1080 && height == 1920) {
            print('输入视频分辨率已为1080x1920，跳过转码');
            return videoPath;
          }
        }
      } catch (e) {
        TrackEvent.report('FailResult', 'View', 'exportVideo', { 'content': '检测视频分辨率失败，继续转码流程: $e', 'title': '检测视频分辨率失败' }, '{}');
        // 无法获取分辨率时，继续走转码流程
        print('检测视频分辨率失败，继续转码流程: $e');
      }

      // 获取临时目录
      final tempDir = await getTemporaryDirectory();
      final fileName = videoPath.split('/').last;
      final nameWithoutExtension = fileName.split('.').first;
      final outputPath = '${tempDir.path}/transcoded_${nameWithoutExtension}_${DateTime.now().millisecondsSinceEpoch}.mp4';

      // 检测平台并选择硬件加速
      final isIOS = Platform.isIOS;
      final isAndroid = Platform.isAndroid;
      
      String ffmpegCommand;
      
      if (isIOS) {
        // iOS使用videotoolbox硬件加速
        // -c:v h264_videotoolbox: iOS硬件编码器
        // -b:v 2M: 设置比特率为2Mbps，确保质量
        ffmpegCommand = '-i "$videoPath" -c:v h264_videotoolbox -b:v 2M -c:a aac -vf scale=1080:1920 -r 30 -movflags +faststart -y "$outputPath"';
        print('使用iOS硬件加速 (videotoolbox)');
      } else if (isAndroid) {
        // Android使用mediacodec硬件加速
        // -c:v h264_mediacodec: Android硬件编码器
        // -b:v 2M: 设置比特率为2Mbps，确保质量
        ffmpegCommand = '-i "$videoPath" -c:v h264_mediacodec -b:v 2M -c:a aac -vf scale=1080:1920 -r 30 -movflags +faststart -y "$outputPath"';
        print('使用Android硬件加速 (mediacodec)');
      } else {
        // 其他平台使用软件编码，但优化参数
        // -preset ultrafast: 最快的编码预设
        // -crf 23: 恒定质量因子，平衡质量和速度
        ffmpegCommand = '-i "$videoPath" -c:v libx264 -preset ultrafast -crf 23 -c:a aac -vf scale=1080:1920 -r 30 -movflags +faststart -y "$outputPath"';
        print('使用软件编码 (libx264 ultrafast)');
      }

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
        return await _cropVideoTo9x16Fallback(videoPath, outputPath);
      }
    } catch (e) {
      print('视频转码失败: $e');
      throw Exception('视频转码失败: $e');
    }
  }

  /// 备用转码方法
  /// 使用更简单的参数进行转码，如果硬件加速失败，退回到软件编码
  static Future<String> _cropVideoTo9x16Fallback(
      String inputPath, String outputPath) async {
    try {
      print('尝试备用转码方法');

      // 检测平台，首先尝试简化的硬件加速
      final isIOS = Platform.isIOS;
      final isAndroid = Platform.isAndroid;
      
      String ffmpegCommand;
      
      if (isIOS) {
        // iOS简化的硬件加速
        ffmpegCommand = '-i "$inputPath" -c:v h264_videotoolbox -b:v 1.5M -c:a aac -vf scale=1080:1920 -r 30 -y "$outputPath"';
        print('备用方法：使用iOS简化硬件加速');
      } else if (isAndroid) {
        // Android简化的硬件加速
        ffmpegCommand = '-i "$inputPath" -c:v h264_mediacodec -b:v 1.5M -c:a aac -vf scale=1080:1920 -r 30 -y "$outputPath"';
        print('备用方法：使用Android简化硬件加速');
      } else {
        // 其他平台使用最简单的软件编码
        ffmpegCommand = '-i "$inputPath" -c:v libx264 -preset veryfast -c:a aac -vf scale=1080:1920 -r 30 -y "$outputPath"';
        print('备用方法：使用软件编码 (veryfast)');
      }

      print('执行备用FFmpeg命令: $ffmpegCommand');

      final session = await FFmpegKit.execute(ffmpegCommand);
      final returnCode = await session.getReturnCode();

      if (returnCode?.isValueSuccess() == true) {
        print('备用转码成功: $outputPath');
        return outputPath;
      } else {
        // 如果还是失败，最后尝试最基本的软件编码
        print('硬件加速备用方法失败，尝试最基本的软件编码');
        final basicCommand = '-i "$inputPath" -c:v libx264 -c:a aac -vf scale=1080:1920 -r 30 -y "$outputPath"';
        print('执行基本FFmpeg命令: $basicCommand');
        
        final basicSession = await FFmpegKit.execute(basicCommand);
        final basicReturnCode = await basicSession.getReturnCode();
        
        if (basicReturnCode?.isValueSuccess() == true) {
          print('基本软件编码成功: $outputPath');
          return outputPath;
        } else {
          throw Exception('所有转码方法都失败了');
        }
      }
    } catch (e) {
      print('备用转码失败: $e');
      throw Exception('备用转码失败: $e');
    }
  }

  /// 处理视频变速
  /// [videoPath] 视频文件路径
  /// [speed] 变速倍率，例如1.5表示加速1.5倍
  /// 返回处理后的视频文件路径
  static Future<String> speedUpVideo(String videoPath, double speed) async {
    try {
      print('开始处理视频变速，速度: ${speed}x');
      print('视频路径: $videoPath');

      final directory = await getTemporaryDirectory();
      final outputPath = '${directory.path}/speed_video_${DateTime.now().millisecondsSinceEpoch}.mp4';

      // 计算视频的setpts值（为speed的倒数）
      final setPtsValue = (1 / speed).toStringAsFixed(7);
      
      // 获取输入视频的信息
      final infoSession = await FFprobeKit.getMediaInformation(videoPath);
      final info = infoSession.getMediaInformation();
      if (info == null) throw Exception('无法获取视频信息');

      // 获取视频流信息
      final streams = info.getStreams();
      
      // 找到视频流
      final videoStream = streams.firstWhere(
        (s) => s.getType() == 'video',
        orElse: () => throw Exception('无法找到视频流'),
      );

      // 获取原视频的编码器和比特率
      final codec = videoStream.getCodec();
      final bitrate = videoStream.getBitrate();
      print('原视频编码器: $codec, 比特率: $bitrate');

      // 获取原视频的更多信息以保持质量
      final width = videoStream.getWidth();
      final height = videoStream.getHeight();
      final frameRate = videoStream.getAverageFrameRate();
      final pixelFormat = videoStream.getFormat();
      
      print('原视频分辨率: ${width}x$height, 帧率: $frameRate, 像素格式: $pixelFormat');
      
      // 检测平台并选择最佳编码方式
      final isIOS = Platform.isIOS;
      final isAndroid = Platform.isAndroid;
      
      String ffmpegCmd;
      
      if (isIOS) {
        // iOS使用硬件加速，保持高质量
        if (bitrate != null && bitrate.isNotEmpty) {
          ffmpegCmd = '-y -i $videoPath -filter_complex "[0:v]setpts=${setPtsValue}*PTS[v];[0:a]atempo=$speed[a]" -map "[v]" -map "[a]" -c:v h264_videotoolbox -b:v $bitrate -profile:v high -level:v 4.1 -pix_fmt yuv420p -c:a aac -b:a 192k $outputPath';
        } else {
          ffmpegCmd = '-y -i $videoPath -filter_complex "[0:v]setpts=${setPtsValue}*PTS[v];[0:a]atempo=$speed[a]" -map "[v]" -map "[a]" -c:v h264_videotoolbox -b:v 4M -profile:v high -level:v 4.1 -pix_fmt yuv420p -c:a aac -b:a 192k $outputPath';
        }
        print('使用iOS硬件加速变速');
      } else if (isAndroid) {
        // Android使用硬件加速，保持高质量
        if (bitrate != null && bitrate.isNotEmpty) {
          ffmpegCmd = '-y -i $videoPath -filter_complex "[0:v]setpts=${setPtsValue}*PTS[v];[0:a]atempo=$speed[a]" -map "[v]" -map "[a]" -c:v h264_mediacodec -b:v $bitrate -pix_fmt yuv420p -c:a aac -b:a 192k $outputPath';
        } else {
          ffmpegCmd = '-y -i $videoPath -filter_complex "[0:v]setpts=${setPtsValue}*PTS[v];[0:a]atempo=$speed[a]" -map "[v]" -map "[a]" -c:v h264_mediacodec -b:v 4M -pix_fmt yuv420p -c:a aac -b:a 192k $outputPath';
        }
        print('使用Android硬件加速变速');
      } else {
        // 其他平台使用高质量软件编码
        if (bitrate != null && bitrate.isNotEmpty) {
          ffmpegCmd = '-y -i $videoPath -filter_complex "[0:v]setpts=${setPtsValue}*PTS[v];[0:a]atempo=$speed[a]" -map "[v]" -map "[a]" -c:v libx264 -preset medium -crf 18 -pix_fmt yuv420p -c:a aac -b:a 192k $outputPath';
        } else {
          ffmpegCmd = '-y -i $videoPath -filter_complex "[0:v]setpts=${setPtsValue}*PTS[v];[0:a]atempo=$speed[a]" -map "[v]" -map "[a]" -c:v libx264 -preset medium -crf 18 -pix_fmt yuv420p -c:a aac -b:a 192k $outputPath';
        }
        print('使用软件编码变速 (medium preset, CRF 18)');
      }
      
      print('执行FFmpeg命令: $ffmpegCmd');
      final session = await FFmpegKit.execute(ffmpegCmd);
      
      final ReturnCode? returnCode = await session.getReturnCode();
      if (returnCode?.isValueSuccess() ?? false) {
        print('视频变速处理成功: $outputPath');
        return outputPath;
      } else {
        final String? failStackTrace = await session.getFailStackTrace();
        print('视频变速处理失败，尝试备用方法: $failStackTrace');
        
        // 尝试备用方法：使用更保守的编码设置
        return await _speedUpVideoFallback(videoPath, speed, outputPath);
      }
    } catch (e) {
      print('处理视频变速时发生错误: $e');
      rethrow;
    }
  }

  /// 备用视频变速方法，使用更保守的编码设置
  static Future<String> _speedUpVideoFallback(String videoPath, double speed, String outputPath) async {
    try {
      print('使用备用方法处理视频变速');
      
      final setPtsValue = (1 / speed).toStringAsFixed(7);
      
      // 使用更保守的编码设置，确保兼容性
      final ffmpegCmd = '-y -i $videoPath -filter_complex "[0:v]setpts=${setPtsValue}*PTS[v];[0:a]atempo=$speed[a]" -map "[v]" -map "[a]" -c:v libx264 -preset fast -crf 20 -pix_fmt yuv420p -c:a aac -b:a 128k $outputPath';
      
      print('执行备用FFmpeg命令: $ffmpegCmd');
      final session = await FFmpegKit.execute(ffmpegCmd);
      
      final ReturnCode? returnCode = await session.getReturnCode();
      if (returnCode?.isValueSuccess() ?? false) {
        print('备用视频变速处理成功: $outputPath');
        return outputPath;
      } else {
        final String? failStackTrace = await session.getFailStackTrace();
        throw Exception('备用视频变速处理失败: $failStackTrace');
      }
    } catch (e) {
      print('备用视频变速处理失败: $e');
      rethrow;
    }
  }

  static Future<int> getVideoDuration(String videoPath) async {
    final player = FijkPlayer();
    try {
      print('正在获取视频时长，路径: $videoPath');
      
      await player.setDataSource(videoPath, autoPlay: false);
      await player.prepareAsync();
      
      // 等待播放器准备完成
      final completer = Completer<void>();
      void listener() {
        if (player.state == FijkState.prepared && !completer.isCompleted) {
          completer.complete();
        }
      }
      player.addListener(listener);
      await completer.future;
      player.removeListener(listener);
      
      // 获取时长（毫秒）并转换为秒
      final durationMs = player.value.duration.inMilliseconds;
      final durationSeconds = (durationMs / 1000).round();
      
      print('成功获取视频时长: $durationSeconds秒');
      return durationSeconds;
    } catch (e, stackTrace) {
      print('获取视频时长失败: $e');
      print('错误堆栈: $stackTrace');
      return 0;
    } finally {
      // 确保在任何情况下都释放播放器资源
      await player.release();
    }
  }

  /// 生成带水印的单帧视频
  /// [watermarkImagePath] 水印图片路径
  /// 返回生成的视频文件路径
  static Future<String> generateWatermarkVideo(String watermarkImagePath) async {
    try {
      print('开始生成带水印的单帧视频');
      print('水印图片路径: $watermarkImagePath');

      // 检查水印图片是否存在
      final watermarkFile = File(watermarkImagePath);
      if (!await watermarkFile.exists()) {
        throw Exception('水印图片不存在: $watermarkImagePath');
      }

      // 获取临时目录，使用固定文件名
      final tempDir = await getTemporaryDirectory();
      final outputPath = '${tempDir.path}/fastcut_watermark_single_frame.mp4';
      
      // 删除已存在的文件，确保重新生成正确时长(0.01s)的水印视频
      final outputFile = File(outputPath);
      if (await outputFile.exists()) {
        try {
          await outputFile.delete();
          print('删除旧的水印视频文件: $outputPath');
        } catch (e) {
          print('删除旧文件失败: $e');
        }
      }

      // 检测平台并选择最佳编码方式
      final isIOS = Platform.isIOS;
      final isAndroid = Platform.isAndroid;
      
      String ffmpegCmd;
      
      if (isIOS) {
        // iOS使用videotoolbox硬件加速
        // 创建黑色背景1080x1920，30fps，0.01秒长度，水印居中显示
        ffmpegCmd = '-f lavfi -i color=black:size=1080x1920:duration=0.01:rate=30 '
                   '-i "$watermarkImagePath" '
                   '-filter_complex "[0:v][1:v]overlay=(main_w-overlay_w)/2:(main_h-overlay_h)/2" '
                   '-c:v h264_videotoolbox -b:v 2M -pix_fmt yuv420p -r 30 -t 0.01 '
                   '-movflags +faststart -y "$outputPath"';
        print('使用iOS硬件加速生成水印视频');
      } else if (isAndroid) {
        // Android使用mediacodec硬件加速
        ffmpegCmd = '-f lavfi -i color=black:size=1080x1920:duration=0.01:rate=30 '
                   '-i "$watermarkImagePath" '
                   '-filter_complex "[0:v][1:v]overlay=(main_w-overlay_w)/2:(main_h-overlay_h)/2" '
                   '-c:v h264_mediacodec -b:v 2M -pix_fmt yuv420p -r 30 -t 0.01 '
                   '-movflags +faststart -y "$outputPath"';
        print('使用Android硬件加速生成水印视频');
      } else {
        // 其他平台使用软件编码
        ffmpegCmd = '-f lavfi -i color=black:size=1080x1920:duration=0.01:rate=30 '
                   '-i "$watermarkImagePath" '
                   '-filter_complex "[0:v][1:v]overlay=(main_w-overlay_w)/2:(main_h-overlay_h)/2" '
                   '-c:v libx264 -preset fast -crf 20 -pix_fmt yuv420p -r 30 -t 0.01 '
                   '-movflags +faststart -y "$outputPath"';
        print('使用软件编码生成水印视频');
      }

      print('执行FFmpeg命令: $ffmpegCmd');
      final session = await FFmpegKit.execute(ffmpegCmd);
      
      final ReturnCode? returnCode = await session.getReturnCode();
      if (returnCode?.isValueSuccess() ?? false) {
        print('水印视频生成成功: $outputPath');
        
        // 验证生成的文件是否存在且有效
        final outputFile = File(outputPath);
        if (await outputFile.exists() && await outputFile.length() > 0) {
          print('水印视频文件大小: ${await outputFile.length()} 字节');
          return outputPath;
        } else {
          throw Exception('生成的水印视频文件无效');
        }
      } else {
        final String? failStackTrace = await session.getFailStackTrace();
        print('水印视频生成失败，尝试备用方法: $failStackTrace');
        
        // 尝试备用方法：使用更保守的编码设置
        return await _generateWatermarkVideoFallback(watermarkImagePath, outputPath);
      }
    } catch (e) {
      print('生成水印视频时发生错误: $e');
      rethrow;
    }
  }

  /// 备用水印视频生成方法，使用更保守的编码设置
  static Future<String> _generateWatermarkVideoFallback(String watermarkImagePath, String outputPath) async {
    try {
      print('使用备用方法生成水印视频');
      
      // 使用更保守的编码设置，确保兼容性，时长设置为0.01秒
      final ffmpegCmd = '-f lavfi -i color=black:size=1080x1920:duration=0.01:rate=30 '
                       '-i "$watermarkImagePath" '
                       '-filter_complex "[0:v][1:v]overlay=(main_w-overlay_w)/2:(main_h-overlay_h)/2" '
                       '-c:v libx264 -preset ultrafast -crf 23 -pix_fmt yuv420p -r 30 -t 0.01 '
                       '-movflags +faststart -y "$outputPath"';
      
      print('执行备用FFmpeg命令: $ffmpegCmd');
      final session = await FFmpegKit.execute(ffmpegCmd);
      
      final ReturnCode? returnCode = await session.getReturnCode();
      if (returnCode?.isValueSuccess() ?? false) {
        print('备用水印视频生成成功: $outputPath');
        
        // 验证生成的文件是否存在且有效
        final outputFile = File(outputPath);
        if (await outputFile.exists() && await outputFile.length() > 0) {
          print('备用水印视频文件大小: ${await outputFile.length()} 字节');
          return outputPath;
        } else {
          throw Exception('备用生成的水印视频文件无效');
        }
      } else {
        final String? failStackTrace = await session.getFailStackTrace();
        throw Exception('备用水印视频生成失败: $failStackTrace');
      }
    } catch (e) {
      print('备用水印视频生成失败: $e');
      rethrow;
    }
  }

  /// 简单的两个视频文件合并方法
  /// [firstVideoPath] 第一个视频文件路径
  /// [secondVideoPath] 第二个视频文件路径
  /// 返回合并后的视频文件路径
  static Future<String> concatTwoVideos(String firstVideoPath, String secondVideoPath) async {
    try {
      print('开始合并两个视频文件');
      print('第一个视频: $firstVideoPath');
      print('第二个视频: $secondVideoPath');

      // 检查输入文件是否存在
      final firstFile = File(firstVideoPath);
      final secondFile = File(secondVideoPath);
      
      if (!await firstFile.exists()) {
        throw Exception('第一个视频文件不存在: $firstVideoPath');
      }
      
      if (!await secondFile.exists()) {
        throw Exception('第二个视频文件不存在: $secondVideoPath');
      }

      // 获取临时目录
      final directory = await getTemporaryDirectory();
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final outputPath = '${directory.path}/concat_video_$timestamp.mp4';
      
      // 创建临时文件列表
      final txtPath = '${directory.path}/concat_list_$timestamp.txt';
      final txtFile = File(txtPath);
      
      // 写入文件列表
      final fileContent = "file '$firstVideoPath'\nfile '$secondVideoPath'\n";
      await txtFile.writeAsString(fileContent);
      
      print('文件列表路径: $txtPath');
      print('输出视频路径: $outputPath');

      // 使用 FFmpeg concat 协议合并视频
      // -f concat: 使用 concat 分离器
      // -safe 0: 允许不安全的文件名
      // -i: 输入文件列表
      // -c copy: 复制流而不重新编码（保持原始质量和格式）
      // -y: 覆盖输出文件
      final ffmpegCmd = '-f concat -safe 0 -i "$txtPath" -c copy -y "$outputPath"';
      
      print('执行FFmpeg命令: $ffmpegCmd');
      final session = await FFmpegKit.execute(ffmpegCmd);
      
      // 获取返回码
      final ReturnCode? returnCode = await session.getReturnCode();
      
      // 打印日志用于调试
      final logs = await session.getAllLogs();
      for (final log in logs) {
        print('FFmpeg日志: ${log.getMessage()}');
      }
      
      if (returnCode?.isValueSuccess() ?? false) {
        // 验证输出文件是否存在且有效
        final outputFile = File(outputPath);
        if (await outputFile.exists() && await outputFile.length() > 0) {
          print('视频合并成功: $outputPath');
          print('合并后文件大小: ${await outputFile.length()} 字节');
          
          // 清理临时文件
          try {
            await txtFile.delete();
          } catch (e) {
            print('清理临时文件失败: $e');
          }
          
          return outputPath;
        } else {
          throw Exception('合并后的视频文件无效或不存在');
        }
      } else {
        final String? failStackTrace = await session.getFailStackTrace();
        throw Exception('视频合并失败: $failStackTrace');
      }
    } catch (e) {
      print('合并视频时发生错误: $e');
      rethrow;
    }
  }

}
