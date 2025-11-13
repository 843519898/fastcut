import '../utils/dio/request.dart' show Request;
import 'package:dio/dio.dart' show Options;
import '../models/common.m.dart';

// 商品原创素材搜索
Future<Object> getMaterialSearch(params) async {
  return Request.get('https://api-service.chanxuan.com/zc/v1/material/list', queryParameters: params);
}

// 素材详情
Future<Object> getMaterialDetail(params) async {
  return Request.get('https://api-service.chanxuan.com/zc/v1/material/detail', queryParameters: params);
}

// 素材列表
Future<Object> getVideoMaterialList(params) async {
  return Request.get('https://api-service.chanxuan.com/zc/v1/material/video/list', queryParameters: params);
}

// ai文案改写
Future<Object> chatForGenerateTools(data) async {
  return Request.post('/tool/v1/video/tool/chatForGenerateTools', data: data);
}

// ai文案改写轮巡
Future<Object> getVideoText(params) async {
  return Request.get('/tool/v1/video/tool/videoText', queryParameters: params);
}

// 带货文案轮询
Future<Object> getGenerateTools(params) async {
  return Request.get('/tool/v1/video/tool/getGenerateTools', queryParameters: params);
}

// 带货文案
Future<Object> getUnLockVideoText(data) async {
  return Request.post('/tool/v1/video/tool/unlockVideoText', data: data);
}