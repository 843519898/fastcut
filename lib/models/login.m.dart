/// 用户登录接口返回类型
class LoginMobile {
  int? code;
  String? msg;
  LoginMobileData? data;
  String? type;

  LoginMobile({this.code, this.msg, this.data, this.type});

  LoginMobile.fromJson(Map<String, dynamic> json) {
    code = json['code'];
    msg = json['msg'];
    data = json['data'] != null ? LoginMobileData.fromJson(json['data']) : null;
    type = json['type'];
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = <String, dynamic>{};
    data['code'] = code;
    data['msg'] = msg;
    if (this.data != null) {
      data['data'] = this.data!.toJson();
    }
    data['type'] = type;
    return data;
  }
}

class LoginMobileData {
  String? authorization;
  int? userId;
  String? mobile;
  String? nickname;
  String? avatar;

  LoginMobileData(
      {this.authorization,
      this.userId,
      this.mobile,
      this.nickname,
      this.avatar});

  LoginMobileData.fromJson(Map<String, dynamic> json) {
    authorization = json['authorization'];
    userId = json['userId'];
    mobile = json['mobile'];
    nickname = json['nickname'];
    avatar = json['avatar'];
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = <String, dynamic>{};
    data['authorization'] = authorization;
    data['userId'] = userId;
    data['mobile'] = mobile;
    data['nickname'] = nickname;
    data['avatar'] = avatar;
    return data;
  }
}

/// 用户信息模型
class UserInfo {
  String? token;
  String? wechatStatus;
  bool wvPromoter;
  int errCode;
  String? errMsg;
  String? msg;
  String? rid;

  // 新增字段支持完整用户信息
  int? id;
  String? mobile;
  String? nickname;
  String? avatar;
  int? score;
  int? pendingScore;
  String? phone;
  bool? isNew;
  int? expireTime;
  int? verifyPrivacy;
  Map<String, dynamic>? sysConfig;

  UserInfo({
    this.token,
    this.wechatStatus,
    this.wvPromoter = false,
    this.errCode = 0,
    this.errMsg,
    this.msg,
    this.rid,
    this.id,
    this.mobile,
    this.nickname,
    this.avatar,
    this.score,
    this.pendingScore,
    this.phone,
    this.isNew,
    this.expireTime,
    this.verifyPrivacy,
    this.sysConfig,
  });

  factory UserInfo.fromJson(Map<String, dynamic> json) {
    final data = json['data'] as Map<String, dynamic>?;
    return UserInfo(
      token: data?['token']?.toString(),
      wechatStatus: data?['wechat_status']?.toString(),
      wvPromoter: data?['wv_promoter'] == true || data?['wv_promoter'] == 1,
      errCode: json['errCode'] is int
          ? json['errCode']
          : int.tryParse(json['errCode']?.toString() ?? '') ?? 0,
      errMsg: json['errMsg']?.toString(),
      msg: json['msg']?.toString(),
      rid: json['rid']?.toString(),
      // 解析新增字段
      id: data?['id'] is int
          ? data!['id']
          : int.tryParse(data?['id']?.toString() ?? ''),
      mobile: data?['mobile']?.toString(),
      nickname: data?['nickname']?.toString(),
      avatar: data?['avatar']?.toString(),
      score: data?['score'] is int
          ? data!['score']
          : int.tryParse(data?['score']?.toString() ?? ''),
      pendingScore: data?['pending_score'] is int
          ? data!['pending_score']
          : int.tryParse(data?['pending_score']?.toString() ?? ''),
      phone: data?['phone']?.toString(),
      isNew: data?['is_new'] == true || data?['is_new'] == 1,
      expireTime: data?['expire_time'] is int
          ? data!['expire_time']
          : int.tryParse(data?['expire_time']?.toString() ?? ''),
      verifyPrivacy: data?['verify_privacy'] is int
          ? data!['verify_privacy']
          : int.tryParse(data?['verify_privacy']?.toString() ?? ''),
      sysConfig: data?['sys_config'] as Map<String, dynamic>?,
    );
  }

  /// 转换为UserProvider期望的格式
  Map<String, dynamic> toUserProviderJson() {
    return {
      'token': token ?? '',
      'wechat_status': wechatStatus ?? '',
      'wv_promoter': wvPromoter,
      'id': '', // 如果需要的话可以从其他地方获取
      'nickname': '', // 从其他地方获取用户昵称
      'avatar': '', // 从其他地方获取用户头像
      'id': id?.toString() ?? '',
      'nickname': nickname ?? '',
      'avatar': avatar ?? '',
      'mobile': mobile ?? '',
      'phone': phone ?? '',
      'score': score ?? 0,
      'pending_score': pendingScore ?? 0,
      'is_new': isNew ?? false,
      'expire_time': expireTime ?? 0,
      'verify_privacy': verifyPrivacy ?? 0,
    };
  }

  /// 获取用户token
  String get userToken => token ?? '';

  /// 判断是否登录成功
  bool get isSuccess => errCode == 0 && token?.isNotEmpty == true;

  /// 获取错误信息
  String get errorMessage => errMsg ?? msg ?? '未知错误';

  /// 是否为微信推广员
  bool get isWechatPromoter => wvPromoter;

  /// 获取微信状态
  String get wechatStatusValue => wechatStatus ?? '';
}
