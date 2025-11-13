class VoidResponseModel {
  int code = 0;
  String? msg;
  String? rid;

  VoidResponseModel({this.code = 0, this.msg, this.rid});

  factory VoidResponseModel.fromJson(Map<String, dynamic> json) {
    return VoidResponseModel(
      code: json['code'] is int
          ? json['code']
          : int.tryParse(json['code']?.toString() ?? '') ?? 0,
      msg: json['msg']?.toString(),
      rid: json['rid']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'code': code,
      'msg': msg,
      'rid': rid,
    };
  }
}
