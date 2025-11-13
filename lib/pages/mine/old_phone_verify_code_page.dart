import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:pinput/pinput.dart';
import '../../components/kj_colors/kj_colors.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../../../extension/kj_text_styles.dart';
import '../../../extension/kj_insets.dart';
import '../../../extension/kj_radius.dart';
import '../../../services/common_service.dart';
import '../../pages/login/loginApi/login_api.dart';
import '../../../routes/route_name.dart';
import 'package:provider/provider.dart';
import '../../provider/user_provider.dart';
import '../login/captcha_slider_dialog.dart'; //滑块
import '../../../config/app_env.dart';

/// 旧手机号验证码页面
class OldPhoneVerifyCodePage extends StatefulWidget {
  final dynamic params;

  const OldPhoneVerifyCodePage({super.key, this.params});
  @override
  State<OldPhoneVerifyCodePage> createState() => _OldPhoneVerifyCodePageState();
}

class _OldPhoneVerifyCodePageState extends State<OldPhoneVerifyCodePage> {
  final TextEditingController _codeController = TextEditingController();
  int _seconds = 60;
  late String _oldPhone;
  late String _maskedPhone;

  @override
  void initState() {
    super.initState();
    // 从UserProvider获取当前绑定的手机号
    final userProvider = Provider.of<UserProvider>(context, listen: false);
    _oldPhone = userProvider.userInfo?['mobile'] ?? '';
    _maskedPhone = _maskPhone(_oldPhone);

    // 延迟到下一帧执行，确保widget树构建完成
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _sendInitialCode();
    });
  }

  String _maskPhone(String phone) {
    if (phone.length == 11) {
      return '${phone.substring(0, 3)}****${phone.substring(7)}';
    }
    return phone;
  }

  void _startCountdown() {
    setState(() {
      _seconds = 60;
    });
    _continueCountdown();
  }

  void _continueCountdown() {
    Future.delayed(const Duration(seconds: 1), () {
      if (mounted && _seconds > 0) {
        setState(() {
          _seconds--;
        });
        _continueCountdown();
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
                    child: Icon(
                      CupertinoIcons.back,
                      color: Colors.black,
                      size: 24,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: 40),
            // 标题
            Padding(
              padding: KJInsets.pagePadding,
              child: Text('验证原手机号', style: KJTextStyles.title),
            ),
            SizedBox(height: KJInsets.gap8),
            // 副标题+倒计时
            Padding(
              padding: KJInsets.pagePadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('为了您的账号安全，请先验证原手机号', style: KJTextStyles.subtitle),
                  SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Text('已发送至 ', style: KJTextStyles.subtitle),
                          Text(_maskedPhone, style: KJTextStyles.input),
                        ],
                      ),
                      TextButton(
                        onPressed: _seconds == 0 ? _resendCode : null,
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
                          _verifyOldPhoneCode();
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

  /// 发送初始验证码
  Future<void> _sendInitialCode() async {
    try {
      final isSuccess = await _showCaptchaDialog();
      if (isSuccess) {
        _startCountdown();
      }
    } catch (e) {
      print('发送初始验证码失败: $e');
    }
  }

  /// 重新发送验证码
  Future<void> _resendCode() async {
    final isSuccess = await _showCaptchaDialog();
    if (isSuccess) {
      _startCountdown();
    }
  }

  /// 显示滑块验证对话框
  Future<bool> _showCaptchaDialog() async {
    // 保存当前上下文，避免在异步回调中使用可能失效的context
    final BuildContext dialogContext = context;
    try {
      // 显示滑块验证对话框并等待结果
      final bool? isVerified = await showDialog<bool>(
        context: dialogContext,
        barrierDismissible: false,
        builder: (context) => CaptchaSliderDialog(
          url: AppEnv.captchaBaseUrl,
          onVerify: (ticket) async {
            // 校验成功回调
            print('获取到ticket: $ticket');
            try {
              final model = await CASApi.fetchSendCodeFor(
                action: 'authorizeWithRegister',
                mobile: _oldPhone,
                ticket: ticket,
              );
              print('dqm-code: ${model.code}, msg: ${model.msg}');
              if (model.code == 0 || model.code == 200) {
                Fluttertoast.showToast(
                  msg: '短信发送成功',
                  gravity: ToastGravity.CENTER,
                );
                if (context.mounted) Navigator.of(context).pop(true);
              } else {
                Fluttertoast.showToast(
                  msg: '${model.msg}',
                  gravity: ToastGravity.CENTER,
                );
                if (context.mounted) Navigator.of(context).pop(false);
              }
            } catch (e) {
              print('发送验证码错误: $e');
              Fluttertoast.showToast(
                msg: '发送失败，请重试',
                gravity: ToastGravity.CENTER,
              );
              if (context.mounted) Navigator.of(context).pop(false);
            }
          },
          onClose: () {
            // 用户主动关闭
            print('用户关闭滑块弹窗');
            Navigator.of(context).pop(false);
          },
        ),
      );
      return isVerified ?? false;
    } catch (e) {
      print('滑块验证异常: $e');
      return false;
    }
  }

  /// 发送验证码到旧手机号
  Future<void> _sendVerificationCode() async {
    final result = await sendSms({
      'scene': 'change_mobile_old', // 验证旧手机号的场景
      'phone': _oldPhone,
    });

    if (result is Map<String, dynamic>) {
      final errCode = result['errCode'] ?? -1;
      final errMsg = result['errMsg'] ?? '发送失败';

      if (errCode != 0) {
        throw Exception(errMsg);
      }
    } else {
      throw Exception('发送验证码返回数据格式错误');
    }
  }

  /// 验证旧手机号验证码并获取casToken
  Future<void> _verifyOldPhoneCode() async {
    try {
      Fluttertoast.showToast(msg: '正在验证...');

      // 调用casLogin接口验证验证码并获取token
      final loginRes = await casLogin({
        'appid': 10066,
        'grant_type': 'code',
        'mobile': _oldPhone,
        'device': 'IOS',
        'code': _codeController.text,
      });

      print('旧手机号验证返回: $loginRes');

      final loginData = loginRes as Map<String, dynamic>;
      if (loginData['data']?["token"] != null) {
        final casToken = loginData['data']!["token"] as String;

        print('获取到旧手机号casToken: $casToken');
        Fluttertoast.showToast(msg: '验证成功');

        if (!mounted) return;

        // 跳转到输入新手机号页面，传递casToken
        Navigator.pushReplacementNamed(
          context,
          RouteName.changePhone,
          arguments: {
            'casToken': casToken,
          },
        );
      } else {
        final errMsg = loginData['msg'] ?? '验证失败';
        Fluttertoast.showToast(msg: errMsg);
      }
    } catch (e) {
      print('验证旧手机号异常: $e');
      Fluttertoast.showToast(msg: '验证失败: $e');
    }
  }
}
