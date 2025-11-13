/// 设置状态数据模型
class SettingStatusModel {
  final bool hasPassword;
  final bool hasWechat;

  SettingStatusModel({
    required this.hasPassword,
    required this.hasWechat,
  });

  factory SettingStatusModel.fromJson(Map<String, dynamic> json) {
    return SettingStatusModel(
      hasPassword: json['has_password'] ?? false,
      hasWechat: json['has_wechat'] ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'has_password': hasPassword,
      'has_wechat': hasWechat,
    };
  }
}

/// 设置API响应模型
class SettingApiResponse {
  final int code;
  final SettingStatusModel? data;
  final int errCode;
  final String errMsg;
  final String msg;
  final String rid;

  SettingApiResponse({
    required this.code,
    this.data,
    required this.errCode,
    required this.errMsg,
    required this.msg,
    required this.rid,
  });

  factory SettingApiResponse.fromJson(Map<String, dynamic> json) {
    return SettingApiResponse(
      code: json['code'] ?? 0,
      data: json['data'] != null
          ? SettingStatusModel.fromJson(json['data'])
          : null,
      errCode: json['errCode'] ?? 0,
      errMsg: json['errMsg'] ?? '',
      msg: json['msg'] ?? '',
      rid: json['rid'] ?? '',
    );
  }

  bool get isSuccess => code == 0 || code == 200;
}
