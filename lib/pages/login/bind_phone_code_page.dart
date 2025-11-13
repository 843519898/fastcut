import 'package:flutter/material.dart';
import 'package:flutter_module/config/app_env.dart';
import 'package:pinput/pinput.dart';
import '../../components/kj_colors/kj_colors.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'captcha_slider_dialog.dart'; //滑块
import '../../../extension/kj_text_styles.dart';
import '../../../extension/kj_insets.dart';
import '../../../extension/kj_radius.dart';
import '../../../routes/route_name.dart';
import '../../pages/login/loginApi/login_api.dart';
import '../../../services/common_service.dart';
import '../../../utils/tool/token_manager.dart';
import '../../../config/common_config.dart';
import '../../../provider/user_provider.dart';
import '../../../models/login.m.dart';
import 'package:provider/provider.dart';

//微信绑定手机号输入验证码页面
class BindPhoneCodePage extends StatefulWidget {
  final dynamic params;

  const BindPhoneCodePage({super.key, this.params});
  @override
  State<BindPhoneCodePage> createState() => _BindPhoneCodePageState();
}

class _BindPhoneCodePageState extends State<BindPhoneCodePage> {
  final TextEditingController _codeController = TextEditingController();
  int _seconds = 60;
  late String _originalPhone;
  late String _maskedPhone;
  late String _unionid;

  @override
  void initState() {
    super.initState();
    _originalPhone = widget.params["phone"];
    _unionid = widget.params["unionid"];
    _maskedPhone = _maskPhone(widget.params["phone"]);
    _sendCodeButtonAction();
  }

  String _maskPhone(String phone) {
    if (phone.length == 11) {
      return '${phone.substring(0, 3)}****${phone.substring(7)}';
    }
    return phone;
  }

  void _startCountdown() {
    Future.delayed(const Duration(seconds: 1), () {
      if (mounted && _seconds > 0) {
        setState(() {
          _seconds--;
        });
        _startCountdown();
      }
    });
  }

  bool get isCodeValid =>
      _codeController.text.length == 6 &&
      RegExp(r'^\d{6}$').hasMatch(_codeController.text);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KJColors.color_gray_fill_8,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 导航栏
            Padding(
              padding: KJInsets.pagePadding.copyWith(top: 12, bottom: 0),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Text('取消', style: KJTextStyles.nav),
                  ),
                ],
              ),
            ),
            SizedBox(height: 40),
            // 标题
            Padding(
              padding: KJInsets.pagePadding,
              child: Text('手机验证码', style: KJTextStyles.title),
            ),
            SizedBox(height: KJInsets.gap8),
            // 副标题+倒计时
            Padding(
              padding: KJInsets.pagePadding,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Text('已发送至 ', style: KJTextStyles.subtitle),
                      Text(_maskedPhone, style: KJTextStyles.input),
                    ],
                  ),
                  TextButton(
                    onPressed: _seconds == 0 ? _sendCodeButtonAction : null,
                    style: TextButton.styleFrom(
                      foregroundColor: KJColors.color_gray_text_5,
                      textStyle: KJTextStyles.subtitle,
                      padding: EdgeInsets.zero,
                      minimumSize: Size(0, 0),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      _seconds > 0 ? '${_seconds}s后重新获取' : '重新获取',
                      style: KJTextStyles.subtitle.copyWith(
                        color: _seconds == 0
                            ? KJColors.color_primary_1
                            : KJColors.color_gray_text_5,
                        decoration: _seconds == 0
                            ? TextDecoration.none
                            : TextDecoration.none,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: 32),
            // 验证码输入框
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Pinput(
                length: 6,
                controller: _codeController,
                defaultPinTheme: PinTheme(
                  width: 48,
                  height: 56,
                  textStyle: KJTextStyles.title.copyWith(fontSize: 20),
                  decoration: BoxDecoration(
                    color: KJColors.color_gray_fill_6,
                    borderRadius: KJRadius.r12,
                  ),
                ),
                focusedPinTheme: PinTheme(
                  width: 48,
                  height: 56,
                  textStyle: KJTextStyles.title.copyWith(fontSize: 20),
                  decoration: BoxDecoration(
                    color: KJColors.color_gray_fill_6,
                    border: Border.all(
                      color: KJColors.color_primary_1,
                      width: 2,
                    ),
                    borderRadius: KJRadius.r12,
                  ),
                ),
                onChanged: (_) => setState(() {}),
                keyboardType: TextInputType.number,
                showCursor: true,
              ),
            ),
            SizedBox(height: 40),
            // 下一步按钮
            Padding(
              padding: KJInsets.pagePadding,
              child: SizedBox(
                width: double.infinity,
                height: 49,
                child: ElevatedButton(
                  onPressed: isCodeValid
                      ? () {
                          _fetchverifyCode();
                        }
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isCodeValid
                        ? KJColors.color_gray_fill_9
                        : KJColors.color_gray_fill_4,
                    foregroundColor: KJColors.color_white_text_7,
                    shape: RoundedRectangleBorder(borderRadius: KJRadius.r24),
                    elevation: 0,
                    textStyle: KJTextStyles.button,
                  ),
                  child: Text('下一步'),
                ),
              ),
            ),
            const Spacer(),
          ],
        ),
      ),
    );
  }

  Future<void> _sendCodeButtonAction() async {
    final isSuccess = await _showCaptchaDialog();
    if (isSuccess) {
      _startCountdown();
    }
  }

  Future<bool> _showCaptchaDialog() async {
    // 保存当前上下文，避免在异步回调中使用可能失效的context
    final BuildContext dialogContext = context;
    try {
      // 显示滑块验证对话框并等待结果
      final bool? isVerified = await showDialog(
        context: dialogContext,
        barrierDismissible: false,
        builder: (context) => CaptchaSliderDialog(
          url: AppEnv.captchaBaseUrl,
          onVerify: (ticket) {
            // 校验成功回调
            print('获取到ticket: $ticket');
            CASApi.fetchSendCodeFor(
              action: 'authorizeWithRegister',
              mobile: _originalPhone,
              ticket: ticket,
            ).then((model) {
              print('dqm-code: ${model.code}, msg: ${model.msg}');
              Navigator.of(context).pop(); // 强制关闭弹窗
              if (model.code == 0 || model.code == 200) {
                Fluttertoast.showToast(
                  msg: '短信发送成功',
                  toastLength: Toast.LENGTH_SHORT,
                  gravity: ToastGravity.CENTER,
                  backgroundColor: Colors.black87,
                  textColor: Colors.white,
                  fontSize: 16.0,
                );
                _startCountdown();
              } else {
                Fluttertoast.showToast(
                  msg: '${model.msg}',
                  toastLength: Toast.LENGTH_SHORT,
                  gravity: ToastGravity.CENTER,
                  backgroundColor: Colors.black87,
                  textColor: Colors.white,
                  fontSize: 16.0,
                );
              }
            });
          },
          onClose: () {
            // 用户主动关闭
            print('用户关闭滑块弹窗');
          },
        ),
      );
      return isVerified ?? false;
    } catch (e) {
      print('滑块验证异常: $e');
      return false;
    }
  }

  ///校验验证码
  Future<void> _fetchverifyCode() async {
    final loginRes = await casLogin({
      'appid': 10066,
      'grant_type': 'code',
      'mobile': _originalPhone,
      'device': 'IOS',
      'code': _codeController.text,
      'unionid': _unionid,
    });

    final loginData = loginRes as Map<String, dynamic>;
    if (loginData['data']?["token"] != null) {
      final token = loginData['data']!["token"] as String;
      //将2个信息绑定在一起
      _bindPhoneAndWechat(token);
    } else {
      // 通知等待登录结果的调用者：登录失败
      TokenManager.completeLoginResult(false);
    }
  }

  ///绑定微信和手机号
  Future<void> _bindPhoneAndWechat(String casToken) async {
    try {
      // 调用微信绑定手机号接口
      final loginRes = await casWXBindPhoneLogin({
        'channel_id': '10066',
        'unionid': _unionid,
        'token': casToken,
      });

      print('微信绑定手机号返回: $loginRes');

      // 检查绑定结果
      if (loginRes is Map<String, dynamic>) {
        final errCode = loginRes['errCode'] ?? -1;
        final errMsg = loginRes['errMsg'] ?? '绑定失败';
        final data = loginRes['data'] as Map<String, dynamic>?;

        if (errCode == 0 && data != null) {
          // 绑定成功，保存用户信息
          await _saveUserInfoAndComplete(data);
        } else {
          // 绑定失败
          print('微信绑定手机号失败: $errMsg');
          Fluttertoast.showToast(msg: errMsg);
          TokenManager.completeLoginResult(false);
        }
      } else {
        print('微信绑定手机号返回数据格式错误');
        Fluttertoast.showToast(msg: '绑定失败，返回数据格式错误');
        TokenManager.completeLoginResult(false);
      }
    } catch (e) {
      print('微信绑定手机号异常: $e');
      Fluttertoast.showToast(msg: '绑定失败: $e');
      TokenManager.completeLoginResult(false);
    }
  }

  ///保存用户信息并完成登录
  Future<void> _saveUserInfoAndComplete(Map<String, dynamic> userData) async {
    try {
      // 提取用户信息
      final token = userData['token'] as String?;
      final userId = userData['id'];
      final nickname = userData['nickname'] as String?;
      final phone = userData['phone'] as String?;
      final avatar = userData['avatar'] as String?;
      final expireTime = userData['expire_time'];
      final platform = userData['platform'] as String?;
      final unionid = userData['unionid'] as String?;

      if (token == null || token.isEmpty) {
        throw Exception('未获取到有效的token');
      }

      // 1. 保存token到本地
      await TokenManager.saveToken(token);

      // 2. 构建UserInfo模型实例 - 保持与其他登录方式的一致性
      final userInfo = UserInfo(
        token: token,
        errCode: 0,
        errMsg: null,
        msg: '微信绑定手机号登录成功',
        rid: null,
        id: userId is int ? userId : int.tryParse(userId?.toString() ?? ''),
        mobile: phone,
        nickname: nickname,
        avatar: avatar,
        phone: phone,
        expireTime: expireTime is int
            ? expireTime
            : int.tryParse(expireTime?.toString() ?? ''),
        wechatStatus: 'bound',
        wvPromoter: false,
      );

      // 3. 保存用户信息到本地 - 使用toJson()保存完整格式
      await TokenManager.saveUserInfo(userInfo.toUserProviderJson());

      // 4. 更新UserProvider - 使用toUserProviderJson()保存扁平格式
      if (mounted) {
        try {
          final userProvider =
              Provider.of<UserProvider>(context, listen: false);
          await userProvider.updateUserInfo(userInfo.toUserProviderJson());
          print('UserProvider更新成功');
        } catch (e) {
          print('更新UserProvider失败: $e');
        }
      }

      // 5. 获取更完整的用户信息
      await _fetchAndUpdateUserInfo();

      print('微信绑定手机号登录成功');
      Fluttertoast.showToast(msg: '登录成功');

      // 通知等待登录结果的调用者：登录成功
      //加延迟，确保比token设置的慢，不然直接发送给H5会导致重复弹出登录
      await Future.delayed(const Duration(milliseconds: 1000));
      TokenManager.completeLoginResult(true);

      //  返回到登录前的页面（与其他登录方式保持一致）
      if (mounted) {
        // 类似于normal_login_page.dart的处理方式
        // 先返回到绑定手机号页面，再返回到登录页面，最后返回到调用登录的页面
        Navigator.of(context)
            .popUntil((route) => route.settings.name == RouteName.appMain);
      }
    } catch (e) {
      print('保存用户信息失败: $e');
      Fluttertoast.showToast(msg: '登录失败: $e');
      TokenManager.completeLoginResult(false);
    }
  }

  ///获取并更新完整的用户信息
  Future<void> _fetchAndUpdateUserInfo() async {
    try {
      // 调用common_service中的getUserInfo接口获取更完整的用户信息
      final response = await getUserInfo();

      if (response != null && mounted) {
        final userInfoMap = response as Map<String, dynamic>;
        // 如果API返回的是嵌套格式，需要提取data部分
        final userData =
            userInfoMap['data'] as Map<String, dynamic>? ?? userInfoMap;

        // 获取当前Provider中的基本信息（token等）
        final userProvider = Provider.of<UserProvider>(context, listen: false);
        final currentInfo = Map<String, dynamic>.from(userProvider.userInfo);

        // 合并基本信息和详细信息
        final completeUserInfo = {
          ...currentInfo,
          ...userData,
        };

        await userProvider.updateUserInfo(completeUserInfo);
        print('完整用户信息更新成功');
      }
    } catch (e) {
      print('获取完整用户信息异常: $e');
      // 不影响主流程，只是获取详细信息失败
    }
  }
}
