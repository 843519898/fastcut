import 'dart:convert';
import 'package:dio/dio.dart';
import '../../../config/app_config.dart';

/*
 * Log 拦截器
 */
class LogsInterceptors extends InterceptorsWrapper {
  // 请求拦截
  @override
  onRequest(RequestOptions options, handler) async {
    if (AppConfig.DEBUG) {
      print(
          """请求url：${options.baseUrl + options.path}\n请求类型：${options.method}\n请求头：${options.headers.toString()}\nparams参数: ${options.queryParameters}""");
      if (options.data != null) {
        print("""data参数: ${options.data}""");
      }
    }
    return handler.next(options);
  }

  // 响应拦截
  @override
  onResponse(response, handler) async {
    if (AppConfig.DEBUG) {
      print('返回参数: $response');
    }

    try {
      // 如果响应为空，返回空JSON对象字符串
      if (response?.data == null || (response.data is String && (response.data as String).isEmpty)) {
        response.data = "{}";
        return handler.next(response);
      }
      
      // 如果响应已经是字符串类型
      if (response.data is String) {
        // 尝试解析JSON，如果失败则返回空对象
        try {
          json.decode(response.data as String);
          return handler.next(response);
        } catch (e) {
          response.data = "{}";
          return handler.next(response);
        }
      }
      
      // 如果响应是其他类型，转换为JSON字符串
      response.data = json.encode(response.data);
      return handler.next(response);
    } catch (e) {
      // 发生任何错误时，返回空JSON对象字符串
      response.data = "{}";
      return handler.next(response);
    }
  }

  // 请求失败拦截
  @override
  onError(DioException err, handler) async {
    if (AppConfig.DEBUG) {
      print('请求异常信息: ${err.error}');
    }
    return handler.next(err);
  }
}
