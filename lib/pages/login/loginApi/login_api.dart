import 'package:dio/dio.dart';
import 'void_response_model.dart';
import '../../../services/common_service.dart';
import '../../../models/login.m.dart'; // 导入UserInfo模型

enum CASSendCodeType {
  authorize, //登录认证
  register, //注册
  authorizeWithRegister, //注册并登录
}

class LoginData {
  final int? expireTime;
  final String? token;
  final String? version;

  LoginData({this.expireTime, this.token, this.version});

  factory LoginData.fromJson(Map<String, dynamic> json) {
    return LoginData(
      expireTime: json['expire_time'] is int
          ? json['expire_time']
          : int.tryParse(json['expire_time']?.toString() ?? ''),
      token: json['token']?.toString(),
      version: json['version']?.toString(),
    );
  }
}

class LoginResponseModel {
  final int code;
  final String? msg;
  final UserInfo? data;
  final String? rid;
  final String? unionid;

  LoginResponseModel(
      {required this.code, this.msg, this.data, this.unionid, this.rid});

  factory LoginResponseModel.fromJson(Map<String, dynamic> json) {
    return LoginResponseModel(
      code: json['code'] is int
          ? json['code']
          : int.tryParse(json['code']?.toString() ?? '') ?? 0,
      msg: json['msg']?.toString(),
      data: json['data'] != null ? UserInfo.fromJson(json) : null,
      unionid: json['data']?.toString(),
      rid: json['rid']?.toString(),
    );
  }
}

class ResetPWDataModel {
  String? ticket;
  ResetPWDataModel({this.ticket});

  factory ResetPWDataModel.fromJson(Map<String, dynamic> json) {
    return ResetPWDataModel(
      ticket: json['ticket']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'ticket': ticket,
    };
  }
}

class ResetPWResponseModel {
  int code = 0;
  String? msg;
  String? success;
  String? rid;
  ResetPWDataModel? data;

  ResetPWResponseModel({
    this.code = 0,
    this.msg,
    this.success,
    this.rid,
    this.data,
  });

  factory ResetPWResponseModel.fromJson(Map<String, dynamic> json) {
    return ResetPWResponseModel(
      code: json['code'] is int
          ? json['code']
          : int.tryParse(json['code']?.toString() ?? '') ?? 0,
      msg: json['msg']?.toString(),
      success: json['success']?.toString(),
      rid: json['rid']?.toString(),
      data:
          json['data'] != null ? ResetPWDataModel.fromJson(json['data']) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'code': code,
      'msg': msg,
      'success': success,
      'rid': rid,
      'data': data?.toJson(),
    };
  }
}

/// 第三方登录类型
enum ThirdPartyLoginType {
  wechat, // 微信
  apple, // Apple
  aliyun, // 阿里云一键登录
}

/// 第三方登录请求数据
class ThirdPartyLoginData {
  final ThirdPartyLoginType type;
  final String? accessToken;
  final String? openid;
  final String? unionid;
  final String? authCode;
  final String? identityToken;
  final String? nickname;
  final String? avatar;
  final Map<String, dynamic>? extraData;

  ThirdPartyLoginData({
    required this.type,
    this.accessToken,
    this.openid,
    this.unionid,
    this.authCode,
    this.identityToken,
    this.nickname,
    this.avatar,
    this.extraData,
  });

  Map<String, dynamic> toJson() {
    final data = <String, dynamic>{
      'login_type': _getLoginTypeString(),
    };

    if (accessToken != null) data['access_token'] = accessToken;
    if (openid != null) data['openid'] = openid;
    if (unionid != null) data['unionid'] = unionid;
    if (authCode != null) data['auth_code'] = authCode;
    if (identityToken != null) data['identity_token'] = identityToken;
    if (nickname != null) data['nickname'] = nickname;
    if (avatar != null) data['avatar'] = avatar;
    if (extraData != null) data.addAll(extraData!);

    return data;
  }

  String _getLoginTypeString() {
    switch (type) {
      case ThirdPartyLoginType.wechat:
        return 'wechat';
      case ThirdPartyLoginType.apple:
        return 'apple';
      case ThirdPartyLoginType.aliyun:
        return 'aliyun';
    }
  }
}

/// CAS相关接口
class CASApi {
  /// 发送CAS验证码
  static Future<VoidResponseModel> fetchSendCodeFor({
    required String action,
    required String mobile,
    required String ticket,
  }) async {
    try {
      final data = {
        'action': action,
        'appid': 10066,
        'mobile': mobile,
        'ticket': ticket,
      };
      final response = await getPhoneCode(data);
      final dynamic responseData = response is Map ? response : null;

      if (responseData == null) {
        return VoidResponseModel(code: -1, msg: '响应数据为空', rid: '');
      }

      print('发送验证码响应数据: $responseData');

      // 使用标准的fromJson方法
      try {
        final VoidResponseModel model =
            VoidResponseModel.fromJson(responseData);
        print('解析成功: code=${model.code}, msg=${model.msg}, rid=${model.rid}');
        return model;
      } catch (e) {
        print('JSON解析失败: $e');
        // 手动创建对象作为fallback
        final model = VoidResponseModel(
          code: responseData['code'] ?? -1,
          msg: responseData['msg'] ?? '解析失败',
          rid: responseData['rid'] ?? '',
        );
        print(
            '手动创建对象成功: code=${model.code}, msg=${model.msg}, rid=${model.rid}');
        return model;
      }
    } catch (e) {
      String errorMsg = '网络异常，请稍后重试';
      if (e is DioError) {
        errorMsg = e.message ?? errorMsg;
      } else if (e is Exception) {
        errorMsg = e.toString();
      }
      return VoidResponseModel(code: -1, msg: errorMsg, rid: '');
    }
  }

  /// 登录接口
  static Future<LoginResponseModel> login({
    required String mobile,
    String? code,
    String? password,
    required bool isPasswordLogin,
  }) async {
    try {
      final data = {
        'appid': 10066,
        'grant_type': isPasswordLogin ? 'password' : 'code',
        'mobile': mobile,
        'device': 'PC',
        if (isPasswordLogin) 'password': password else 'code': code,
      };
      final response = await casLogin(data);
      final dynamic responseData = response is Map ? response : null;
      return LoginResponseModel.fromJson(responseData);
    } catch (e) {
      String errorMsg = '网络异常，请稍后重试';
      if (e is DioError) {
        errorMsg = e.message ?? errorMsg;
      } else if (e is Exception) {
        errorMsg = e.toString();
      }
      return LoginResponseModel(code: -1, msg: errorMsg);
    }
  }

  /// 第三方登录接口
  static Future<LoginResponseModel> thirdPartyLogin({
    required ThirdPartyLoginData loginData,
  }) async {
    try {
      final data = {
        'appid': 10066,
        'grant_type': 'third_party',
        'device': 'PC',
        ...loginData.toJson(),
      };
      final response = await casLogin(data);
      final dynamic responseData = response is Map ? response : null;
      return LoginResponseModel.fromJson(responseData);
    } catch (e) {
      String errorMsg = '网络异常，请稍后重试';
      if (e is DioError) {
        errorMsg = e.message ?? errorMsg;
      } else if (e is Exception) {
        errorMsg = e.toString();
      }
      return LoginResponseModel(code: -1, msg: errorMsg);
    }
  }

  /// 阿里一键登录接口
  static Future<UserInfo> aliyunOneClickLogin({
    required String access_token,
    required String channel_id,
  }) async {
    try {
      final data = {
        'access_token': access_token,
        'channel_id': channel_id,
      };
      final response = await oneClickLogin(data);
      final dynamic responseData = response is Map ? response : null;

      if (responseData == null) {
        return UserInfo(errCode: -1, errMsg: '响应数据为空', msg: '响应数据为空');
      }

      print('阿里一键登录响应数据: $responseData');

      // 使用UserInfo.fromJson解析
      try {
        final UserInfo userInfo = UserInfo.fromJson(responseData);
        return userInfo;
      } catch (e) {
        print('UserInfo解析失败: $e');
        // 手动创建UserInfo对象
        return UserInfo(
          errCode: responseData['errCode'] ?? -1,
          errMsg: responseData['errMsg'] ?? '解析失败',
          msg: responseData['msg'] ?? '解析失败',
          rid: responseData['rid'] ?? '',
        );
      }
    } catch (e) {
      String errorMsg = '网络异常，请稍后重试';
      if (e is DioError) {
        errorMsg = e.message ?? errorMsg;
      } else if (e is Exception) {
        errorMsg = e.toString();
      }
      return UserInfo(errCode: -1, errMsg: errorMsg, msg: errorMsg);
    }
  }

  /// 微信登录接口
  static Future<LoginResponseModel> wechatLogin({
    required String code,
    required String channel_id,
  }) async {
    try {
      final data = {
        'code': code,
        'channel_id': channel_id,
      };

      print('微信登录请求数据: $data');

      final response = await casWXLogin(data);
      final dynamic responseData = response is Map ? response : null;
      print('微信登录响应数据: $responseData');
      if (responseData['code'] == 50009) {
        return LoginResponseModel(code: 50009, unionid: responseData['data']);
      } else {
        return LoginResponseModel.fromJson(responseData);
      }
    } catch (e) {
      String errorMsg = '网络异常，请稍后重试';
      if (e is DioError) {
        errorMsg = e.message ?? errorMsg;
      } else if (e is Exception) {
        errorMsg = e.toString();
      }
      return LoginResponseModel(code: -1, msg: errorMsg);
    }
  }

  /// 微信绑定手机号接口
  static Future<LoginResponseModel> wechatBindPhone({
    required String unionid,
    required String token,
    required String channelid,
  }) async {
    try {
      final data = {
        'unionid': unionid,
        'token': token,
        'channel_id': channelid,
      };

      final response = await casWXBindPhoneLogin(data);
      final dynamic responseData = response is Map ? response : null;

      print('微信绑定手机号响应数据: $responseData');
      return LoginResponseModel.fromJson(responseData);
    } catch (e) {
      String errorMsg = '网络异常，请稍后重试';
      if (e is DioError) {
        errorMsg = e.message ?? errorMsg;
      } else if (e is Exception) {
        errorMsg = e.toString();
      }
      return LoginResponseModel(code: -1, msg: errorMsg);
    }
  }

  /// 苹果登录接口
  static Future<LoginResponseModel> appleLogin({
    required String code,
    required String channel_id,
  }) async {
    try {
      final data = {
        'code': code,
        'channel_id': channel_id,
      };
      final response = await casAppleLogin(data);
      final dynamic responseData = response is Map ? response : null;
      if (responseData['code'] == 50010) {
        return LoginResponseModel(code: 50010, data: responseData['data']);
      } else {
        return LoginResponseModel.fromJson(responseData);
      }
    } catch (e) {
      String errorMsg = '网络异常，请稍后重试';
      if (e is DioError) {
        errorMsg = e.message ?? errorMsg;
      } else if (e is Exception) {
        errorMsg = e.toString();
      }
      return LoginResponseModel(code: -1, msg: errorMsg);
    }
  }

  /// 苹果绑定手机号接口
  static Future<LoginResponseModel> appleBindPhone({
    required String state,
    required String token,
    required String channelid,
  }) async {
    try {
      final data = {
        'state': state,
        'token': token,
        'channel_id': channelid,
      };

      final response = await casAppleBindPhoneLogin(data);
      final dynamic responseData = response is Map ? response : null;
      return LoginResponseModel.fromJson(responseData);
    } catch (e) {
      String errorMsg = '网络异常，请稍后重试';
      if (e is DioError) {
        errorMsg = e.message ?? errorMsg;
      } else if (e is Exception) {
        errorMsg = e.toString();
      }
      return LoginResponseModel(code: -1, msg: errorMsg);
    }
  }

  /// 创建通用Token接口（传入castoken获取ckjToken）
  static Future<UserInfo> exchangeToCommonToken({
    required String token,
    required String channel_id,
  }) async {
    try {
      final data = {
        'token': token,
        'channel_id': channel_id,
      };
      final response = await createCommonToken(data);
      final dynamic responseData = response is Map ? response : null;

      if (responseData == null) {
        return UserInfo(errCode: -1, errMsg: '响应数据为空', msg: '响应数据为空');
      }

      // 使用UserInfo.fromJson解析
      try {
        final UserInfo userInfo = UserInfo.fromJson(responseData);
        return userInfo;
      } catch (e) {
        print('UserInfo解析失败: $e');
        // 手动创建UserInfo对象
        return UserInfo(
          errCode: responseData['errCode'] ?? -1,
          errMsg: responseData['errMsg'] ?? '解析失败',
          msg: responseData['msg'] ?? '解析失败',
          rid: responseData['rid'] ?? '',
        );
      }
    } catch (e) {
      String errorMsg = '网络异常，请稍后重试';
      if (e is DioError) {
        errorMsg = e.message ?? errorMsg;
      } else if (e is Exception) {
        errorMsg = e.toString();
      }
      return UserInfo(errCode: -1, errMsg: errorMsg, msg: errorMsg);
    }
  }

  /// 发送CAS短信验证码接口
  static Future<VoidResponseModel> fetchSendChangeCodeFor({
    required String action,
    required String mobile,
    required String ticket,
  }) async {
    try {
      final data = {
        'action': action,
        'mobile': mobile,
        'ticket': ticket,
      };

      final response = await sendSms(data);
      final dynamic responseData = response is Map ? response : null;

      return VoidResponseModel.fromJson(responseData);
    } catch (e) {
      String errorMsg = '网络异常，请稍后重试';
      if (e is DioError) {
        errorMsg = e.message ?? errorMsg;
      } else if (e is Exception) {
        errorMsg = e.toString();
      }
      return VoidResponseModel(code: -1, msg: errorMsg);
    }
  }
}
