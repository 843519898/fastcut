import '../utils/dio/request.dart' show Request;

//  获取商品详情页面
Future<Object> getDetailInfo(params) async {
  return Request.get('/tool/v1/product/detail/getDetail', queryParameters: params);
}

// 商品url转链
Future<Object> getCommonUc(data) async {
  return Request.post('/tool/v1/common/uc', data: data);
}
