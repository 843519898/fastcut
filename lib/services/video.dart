import '../utils/dio/request.dart' show Request;
import 'package:dio/dio.dart' show Options;
import '../models/common.m.dart';

// 获取素材进行合成
Future<Object> getVideoAndMaterial(params) async {
  return Request.get('/tool/v1/video/tool/getVideoAndMaterial',
      queryParameters: params);
}

// 获取oss资源
Future<Object> getVideoResource(params) async {
  return Request.get('/tool/v1/ckj/oss/resource/list', queryParameters: params);
}

// 获取人声资源
Future<Object> getVoiceResource(params) async {
  return Request.get('/tool/v1/ckj/oss/voice/list', queryParameters: params);
}

// 获取资源类型
Future<Object> getVideoCategory(params) async {
  return Request.get('/tool/v1/ckj/oss/category/list', queryParameters: params);
}

// 获取bgm
Future<Object> getBgmList(params) async {
  return Request.get('/tool/v1/ckj/oss/bgm/list', queryParameters: params);
}

// 随机获取素材
Future<Object> getProductRandomMaterialList(params) async {
  return Request.get('/tool/v1/video/tool/productRandomMaterialList',
      queryParameters: params);
}

// 【步骤3】创建TTS语音文字合成任务
Future<Object> createTTs(data) async {
  return Request.post('/tool/v1/tts/task/create', data: data);
}

// 【步骤4】获取TTS语音文字合成任务状态
Future<Object> getTaskTTs(params) async {
  return Request.get('/tool/v1/tts/task/get', queryParameters: params);
}

// 获取所有公共数字人
Future<Object> getPublicDigitalPeople(params) async {
  return Request.get('/digital/digitals/public/models',
      queryParameters: params);
}

// 创建带货数字人视频
Future<Object> createDigitalSales(data) async {
  return Request.post('/digital/tasks/sales', data: data);
}

// 创建口播数字人
Future<Object> createDigitalLive(data) async {
  return Request.post('/digital/tasks/live', data: data);
}

// 根据任务ID查询任务详情
Future<Object> getDigitalTaskDetail(taskId) async {
  return Request.get('/digital/tasks/$taskId');
}

// 获取数字人字体库
Future<Object> getAllDigitalFonts() async {
  return Request.get('/digital/digitals/public/fonts');
}

// 查询数字人合成任务列表
Future<Object> getUserDigitalTaskList(params) async {
  return Request.get('/digital/tasks', queryParameters: params);
}

// 根据code获取功能蝉豆消耗数量
Future<Object> getBenefitByCode(data) async {
  return Request.post('/trade/benefits/use', data: data);
}

// 查询当前用户的会员信息
Future<Object> getVipCurrent() async {
  return Request.get('/trade/vips/current');
}

// 查询当前用户的蝉豆余额
Future<Object> getBeanBalance() async {
  return Request.get('/trade/wallets/current');
}

// 标题改写
Future<Object> changeTitle(data) async {
  return Request.post('/tool/v1/ckj/ai/title', data: data);
}

// 字幕打轴
Future<Object> getAlignmentSrt(data) async {
  return Request.post('/tool/v1/nls/alignment', data: data);
}
