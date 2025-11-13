import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_module/services/vip.dart';
import '../../services/video.dart';
import 'package:flutter_module/utils/event_bus.dart';
import 'components/cost_bean_popup.dart';

/// 数字人管理器
/// 负责处理数字人视频生成、任务轮询、蝉豆相关逻辑
class DigitalHumanManager {
  // 数字人相关状态
  bool isDigitalClip = false;
  bool showBeanPopup = false;
  bool showBackPopup = false;
  bool showJudgeBuyPopup = false;
  bool _isDisposed = false; // 添加销毁标志
  int costTextLength = 0;
  String clipScene = 'SameStyleCut';
  String firstBgAudioUrl = '';
  Map<String, dynamic> _userVip = {};
  Map<String, dynamic> _benefitMap = {};
  Map<String, dynamic> chandouInfo = {'total': 0};
  late StreamSubscription<dynamic> _pauseLoadingSubscription;
  late StreamSubscription<dynamic> _retrySubscription;
  late StreamSubscription<dynamic> _cancelGenerate;

  // 存储上次生成数字人的参数，用于会员弹窗关闭后重新执行
  Map<String, dynamic>? _lastParams;
  Map<String, dynamic>? _lastVideoData;
  BuildContext? _lastContext;

  // 回调函数
  final VoidCallback? onProgressComplete;
  final Function(String)? onError;
  final Function(String, Map<String, dynamic>)? onTaskComplete;
  final Function(bool)? onBackPopupChanged;
  final VoidCallback? onNavigateBack;
  final VoidCallback? onPauseLoading;
  final VoidCallback? onResumeLoading;
  final VoidCallback? onStartProgress;

  Timer? _pollTimer;

  DigitalHumanManager({
    this.onProgressComplete,
    this.onError,
    this.onTaskComplete,
    this.onBackPopupChanged,
    this.onNavigateBack,
    this.onPauseLoading,
    this.onResumeLoading,
    this.onStartProgress,
  });

  /// 初始化数字人逻辑
  Future<void> initDigitalLogic(Map<String, dynamic>? params) async {
    if (params != null) {
      isDigitalClip = params['digital_model_id'] != null;
      clipScene = params['clipScene'] ?? 'SameStyleCut';
    }
    // 初始化时获取背景音频列表
    getVoiceList();

    // 等待VIP和蝉豆信息获取完成
    await _getVipInfo();
    await _getChanDou();

    // 监听暂停loading进度事件
    _pauseLoadingSubscription = EventBus().on('pauseLoadingProgress', (event) {
      if (_isDisposed) {
        print('DigitalHumanManager已销毁，跳过暂停loading进度');
        return;
      }
      // 暂停loading进度
      onPauseLoading?.call();
    });

    // 监听重试数字人生成事件
    _retrySubscription = EventBus().on('retryDigitalVideoGeneration', (event) {
      if (_isDisposed) {
        print('DigitalHumanManager已销毁，跳过重试数字人生成');
        return;
      }
      // 恢复loading进度并重新执行数字人生成逻辑
      onResumeLoading?.call();
      _retryDigitalVideoGeneration();
    });

    // 监听取消数字人生成事件
    _cancelGenerate = EventBus().on('cancelDigitalVideoGeneration', (event) {
      if (_isDisposed) {
        print('DigitalHumanManager已销毁，跳过取消数字人生成');
        return;
      }
      // 返回上一页
      onNavigateBack?.call();
    });
  }

  /// 检查是否为数字人剪辑
  bool get isDigitalClipMode => isDigitalClip;

  /// 生成数字人视频
  Future<void> generateDigitalVideo({
    required Map<String, dynamic> params,
    required Map<String, dynamic> videoData,
    required BuildContext context,
  }) async {
    if (_isDisposed) {
      print('DigitalHumanManager已销毁，跳过生成数字人视频');
      return;
    }

    // 保存参数，用于会员弹窗关闭后重新执行
    _lastParams = params;
    _lastVideoData = videoData;
    _lastContext = context;

    try {
      // 确保VIP和蝉豆信息已获取完成
      if (_benefitMap.isEmpty) {
        print('_benefitMap为空，重新获取VIP信息...');
        await _getVipInfo();
      }
      if (chandouInfo['total'] == 0) {
        print('蝉豆信息为空，重新获取蝉豆信息...');
        await _getChanDou();
      }

      final text = params['text'] ?? params['sayContent'] ?? '';

      // 检查是否有数字人权限
      final digitalCode = _benefitMap['DigitalPersonCut'] ?? 0;
      final hasDigitalPermission = digitalCode > 0;

      // 计算数字人消耗蝉豆
      final costChandou = digitalCode * ((text.length / 6).ceil());

      // 检查是否需要显示蝉豆消耗弹窗
      // 条件：有数字人权限、文本长度大于0、且用户不是免费用户或VIP用户
      final isFreeUser = _userVip['free'] ?? false;
      final shouldShowCostPopup = hasDigitalPermission &&
          text.length > 0 &&
          !isFreeUser &&
          costChandou > 0;

      print(
          '蝉豆弹窗判断: hasDigitalPermission=$hasDigitalPermission, textLength=${text.length}, isFreeUser=$isFreeUser,  costChandou=$costChandou, shouldShow=$shouldShowCostPopup');

      if (shouldShowCostPopup) {
        // 延迟显示消费蝉豆弹窗，避免在 initState 中调用 showDialog
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          // 设置蝉豆弹窗显示状态
          showBeanPopup = true;

          final result = await showCostBeanPopup(
              context: context,
              title: '确定生成数字人视频?',
              costDesc: '生成数字人预估将会消耗 $costChandou 蝉豆',
              confirmText: '立即生成',
              totalRestNum: chandouInfo['total'] ?? 0,
              constBean: costChandou,
              remainingDownloads: chandouInfo['total'] ?? 0,
              benefitCode: 'DigitalPersonCut',
              isSHowDownloads: false);

          // 弹窗关闭后重置状态
          showBeanPopup = false;

          if (result == true) {
            // 用户确认，开始loading进度并执行数字人生成
            onStartProgress?.call();
            await _executeDigitalVideoGeneration(params, videoData);
          } else {
            // 用户取消，返回上一页面
            onNavigateBack?.call();
          }
        });
      } else {
        print('不需要显示弹窗，开始loading进度并直接执行生成');
        print('params: $params, videoData: $videoData');
        // 不需要显示弹窗，开始loading进度并直接执行生成
        onStartProgress?.call();
        await _executeDigitalVideoGeneration(params, videoData);
      }
    } catch (e, stackTrace) {
      print('*** generateDigitalVideo 发生异常 ***');
      print('异常信息: $e');
      print('堆栈跟踪: $stackTrace');
      // onError?.call('数字人视频生成失败: $e');
    }
    print('=== generateDigitalVideo 执行结束 ===');
  }

  /// 重新执行数字人视频生成（会员弹窗关闭后调用）
  Future<void> _retryDigitalVideoGeneration() async {
    if (_isDisposed) {
      print('DigitalHumanManager已销毁，跳过重试数字人视频生成');
      return;
    }

    if (_lastParams != null && _lastVideoData != null && _lastContext != null) {
      // 重新获取最新的VIP和蝉豆信息
      await _getVipInfo();
      await _getChanDou();

      // 重新执行生成逻辑
      await generateDigitalVideo(
        params: _lastParams!,
        videoData: _lastVideoData!,
        context: _lastContext!,
      );
    }
  }

  /// 执行数字人视频生成的核心逻辑
  Future<void> _executeDigitalVideoGeneration(
    Map<String, dynamic> params,
    Map<String, dynamic> videoData,
  ) async {
    if (_isDisposed) {
      print('DigitalHumanManager已销毁，跳过执行数字人视频生成');
      return;
    }

    print('=== _executeDigitalVideoGeneration 开始执行 ===');
    print('params: $params');
    print('videoData keys: ${videoData.keys.toList()}');

    try {
      final digitalModelId = params['digital_model_id'];
      final digitalType = params['type'];
      final awemeId = params['aweme_id'];
      final productId = params['product_id'];
      final text = params['text'] ?? params['sayContent'] ?? '';

      print('解析参数:');
      print('digitalModelId: $digitalModelId');
      print('digitalType: $digitalType');
      print('awemeId: $awemeId');
      print('productId: $productId');
      print('text: $text');

      Map<String, dynamic> response;

      print('准备根据digitalType选择API调用路径...');
      print('digitalType: $digitalType');

      if (digitalType != 'createPeopleSale') {
        print('*** 选择口播数字人API路径 ***');
        final apiParams = {
          'digital_model_id': digitalModelId,
          'task_type': params['task_type'],
          'generate_mode': params['generate_mode'],
          'figure': params['figure'],
          'aweme_id': awemeId,
          'title': videoData['title'] ?? videoData['titleContent'] ?? '',
          'text': text,
          'voice_id': params['voiceContent']?['id'] ?? '',
          'bg_music': params['bgmContent']?['oss_url'] ?? firstBgAudioUrl ?? '',
          'font_id': params['fontContent']?['id'] ?? 1,
          'silent': !(params['isSoundOn'] ?? false),
        };
        print('调用createDigitalLive API，参数: $apiParams');
        response = await createDigitalLive(apiParams) as Map<String, dynamic>;
        print('createDigitalLive API调用完成');
      } else {
        print('*** 选择带货数字人API路径 ***');
        final materialList = videoData['material']
            .map((v) => {
                  'url': v['video_url'],
                  'duration': v['video_duration'],
                  'type': v['material_type'] ?? v['type'],
                })
            .toList();
        print('处理后的material列表: $materialList');

        final apiParams = {
          'digital_model_id': digitalModelId,
          'task_type': params['task_type'],
          'generate_mode': params['generate_mode'],
          'figure': params['figure'],
          'product_id': productId,
          'aweme_id': awemeId,
          'text': text,
          'title': videoData['title'] ?? videoData['titleContent'] ?? '',
          'font_id': params['fontContent']?['id'] ?? 1,
          'voice_id': params['voiceContent']?['id'] ?? '',
          'bg_music': params['bgmContent']?['oss_url'] ?? firstBgAudioUrl ?? '',
          'silent': !(params['isSoundOn'] ?? false),
          'material_awesome': materialList,
        };
        print('调用createDigitalSales API，参数: $apiParams');
        response = await createDigitalSales(apiParams) as Map<String, dynamic>;
        print('createDigitalSales API调用完成');
      }
      print('数字人视频生成响应: $response');
      if (response['code'] == 0) {
        final taskId = response['data'];
        print('获取到任务ID: $taskId');

        // 开始轮询任务状态
        print('准备开始轮询任务');
        _pollDigitalTask(taskId, params, videoData);
      } else {
        print(
            '数字人视频生成失败，错误码: ${response['code']}, 错误信息: ${response['message']}');
        // onError?.call(response['message'] ?? '数字人视频生成失败');
      }
    } catch (e, stackTrace) {
      print('*** _executeDigitalVideoGeneration 发生异常 ***');
      print('异常信息: $e');
      print('堆栈跟踪: $stackTrace');
      // onError?.call('数字人视频生成失败: $e');
    }
  }

  /// 数字人任务轮询
  void _pollDigitalTask(taskId, params, videoData) {
    print('=== 开始轮询数字人任务 ===');
    print('taskId: $taskId');
    print('_isDisposed: $_isDisposed');
    print('当前时间: ${DateTime.now()}');

    // 确保取消之前的轮询
    _pollTimer?.cancel();

    _pollTimer = Timer.periodic(const Duration(seconds: 2), (timer) async {
      print('\n--- 轮询周期开始 ---');
      print('轮询次数: ${timer.tick}');
      print('当前时间: ${DateTime.now()}');
      print('taskId: $taskId');
      print('_isDisposed: $_isDisposed');

      // 检查是否已被销毁
      if (_isDisposed) {
        print('组件已销毁，取消轮询');
        timer.cancel();
        return;
      }

      print('正在发送轮询请求...');
      try {
        print('调用getDigitalTaskDetail，参数: $taskId');
        final response =
            await getDigitalTaskDetail(taskId) as Map<String, dynamic>;
        print('轮询响应原始数据: $response');

        if (response['code'] == 0) {
          final data = response['data'];
          final status = data['status'];
          print('解析到的任务状态: $status');
          print('完整任务数据: $data');

          if (status == 'completed' || status == 'COMPLETED') {
            print('*** 任务完成，准备取消轮询 ***');
            timer.cancel();
            print('轮询已取消');

            if (!_isDisposed) {
              print('调用onProgressComplete回调');
              onProgressComplete?.call();

              // 延迟通知任务完成
              Future.delayed(const Duration(seconds: 2), () {
                if (!_isDisposed) {
                  print('调用onTaskComplete回调');
                  print(
                      '准备传递的数据: video_url=${data['video_url']}, task_id=$taskId');
                  onTaskComplete?.call(taskId.toString(), {
                    'video_url': data['video_url'],
                    'task_id': taskId,
                    'product': params['product'] ?? videoData['product'] ?? {},
                    'digital_model_id': params['digital_model_id'] ??
                        videoData['product'] ??
                        '',
                  });
                  print('onTaskComplete回调已调用');
                }
              });
            }
          } else if (status == 'failed' || status == 'FAILED') {
            print('*** 任务失败，取消轮询 ***');
            timer.cancel();
            if (!_isDisposed) {
              print('任务失败，但暂不调用错误回调');
              // onError?.call('数字人视频生成失败，请重试');
            }
          } else {
            print('任务状态为: $status，继续轮询...');
            print('下次轮询将在2秒后进行');
          }
        } else {
          print('*** 轮询响应错误 ***');
          print('错误码: ${response['code']}');
          print('错误信息: ${response['message']}');
          print('完整响应: $response');
        }
      } catch (e, stackTrace) {
        print('*** 轮询请求发生异常 ***');
        print('异常信息: $e');
        print('堆栈跟踪: $stackTrace');
        print('继续轮询，不中断');
      }

      print('--- 轮询周期结束 ---\n');
    });

    print('轮询定时器已启动');
    print('=== 轮询初始化完成 ===\n');
  }

  /// 显示返回确认弹窗
  void showBackPopupDialog() {
    if (_isDisposed) {
      print('DigitalHumanManager已销毁，跳过显示返回弹窗');
      return;
    }
    showBackPopup = true;
    onBackPopupChanged?.call(true);
  }

  /// 隐藏返回确认弹窗
  void hideBackPopupDialog() {
    if (_isDisposed) {
      print('DigitalHumanManager已销毁，跳过隐藏返回弹窗');
      return;
    }
    showBackPopup = false;
    onBackPopupChanged?.call(false);
  }

  /// 获取返回弹窗状态
  bool get isBackPopupVisible => showBackPopup;

  /// 获取剪辑场景
  String get getClipScene => clipScene;

  /// 获取消费文本长度
  int get getCostTextLength => costTextLength;

  /// 设置消费文本长度
  void setCostTextLength(int length) {
    costTextLength = length;
  }

  /// 获取背景音频URL
  String get getFirstBgAudioUrl => firstBgAudioUrl;

  /// 清理资源
  void dispose() {
    _isDisposed = true;
    _pollTimer?.cancel();
    _pollTimer = null;
    _pauseLoadingSubscription.cancel();
    _retrySubscription.cancel();
    _cancelGenerate.cancel();
  }

  void getVoiceList() async {
    try {
      final res = await getBgmList({'category_id': 5, 'size': 100});
      res as Map;

      // 获取第一项的 oss_url 并赋值给 firstBgAudioUrl
      if (res['code'] == 200 && res['data'] != null) {
        final List dataList = res['data']['list'] ?? [];
        if (dataList.isNotEmpty) {
          firstBgAudioUrl = dataList[0]['oss_url'] ?? '';
        }
      }
    } catch (e) {
      // 获取人声列表失败
    }
  }

  Future<void> _getVipInfo() async {
    try {
      final res = await getUserVip();
      print('获取VIP信息响应: $res');

      // 检查返回数据结构
      if (res is Map<String, dynamic>) {
        // 如果有data字段，提取data内容
        final vipData = res['data'] as Map<String, dynamic>? ?? res;
        print('VIP数据: $vipData');

        // 设置完整的VIP信息
        _userVip = vipData;

        // 检查features字段是否存在且为List类型（注意是复数形式）
        if (vipData['features'] != null && vipData['features'] is List) {
          final featureList = vipData['features'] as List;
          print('特性列表: $featureList');

          _benefitMap = Map.fromEntries(featureList.map((feature) =>
              MapEntry(feature['code'], feature['bean_quantity'])));
          print('构建的_benefitMap: $_benefitMap');
        } else {
          print('features字段不存在或不是List类型: ${vipData['features']}');
          _benefitMap = {};
        }
      } else {
        print('getUserVip返回的不是Map类型: $res');
        _userVip = {};
        _benefitMap = {};
      }
    } catch (e) {
      print('获取VIP信息失败: $e');
      _userVip = {};
      _benefitMap = {};
    }
  }

  Future<void> _getChanDou() async {
    try {
      final res = await getUserChanDou();

      // 检查返回数据结构
      if (res is Map<String, dynamic>) {
        // 如果有data字段，提取data内容
        final chandouData = res['data'] as Map<String, dynamic>? ?? res;
        chandouInfo = chandouData;
      } else {
        chandouInfo = {'total': 0};
      }
    } catch (e) {
      chandouInfo = {'total': 0};
    }
  }
}
