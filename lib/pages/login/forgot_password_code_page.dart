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
import '../../../utils/tool/token_manager.dart';
import '../../../services/common_service.dart';

class ForgotPasswordCodePage extends StatefulWidget {
  final dynamic params;

  const ForgotPasswordCodePage({super.key, this.params});
  @override
  State<ForgotPasswordCodePage> createState() => _ForgotPasswordCodePageState();
}

class _ForgotPasswordCodePageState extends State<ForgotPasswordCodePage> {
  final TextEditingController _codeController = TextEditingController();
  int _seconds = 60;
  late String _originalPhone;
  late String _maskedPhone;
  String _ticket = ''; // 保存滑块验证票据

  @override
  void initState() {
    super.initState();
    _originalPhone = widget.params["phone"];
    _ticket = widget.params["ticket"] ?? ''; // 获取 ticket
    _maskedPhone = _maskPhone(widget.params["phone"]);
    print('ForgotPasswordCodePage接收到ticket: $_ticket');
    _startCountdown();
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
    if (_ticket.isEmpty) {
      Fluttertoast.showToast(msg: '验证票据无效，请重新验证');
      return;
    }

    try {
      Fluttertoast.showToast(msg: '正在重新发送验证码...');

      final model = await CASApi.fetchSendCodeFor(
        action: 'resetpwd',
        mobile: _originalPhone,
        ticket: _ticket,
      );

      if (model.code == 0 || model.code == 200) {
        Fluttertoast.showToast(
          msg: '短信发送成功',
          gravity: ToastGravity.CENTER,
        );
        setState(() {
          _seconds = 60;
        });
        _startCountdown();
      } else {
        Fluttertoast.showToast(
          msg: model.msg ?? '发送失败',
          gravity: ToastGravity.CENTER,
        );
      }
    } catch (e) {
      print('重新发送验证码错误: $e');
      Fluttertoast.showToast(
        msg: '发送失败，请重试',
        gravity: ToastGravity.CENTER,
      );
    }
  }

  Future<void> _fetchverifyCode() async {
    final loginRes = await casLogin({
      'appid': 10066,
      'grant_type': 'code',
      'mobile': _originalPhone,
      'device': 'IOS',
      'code': _codeController.text,
    });

    final loginData = loginRes as Map<String, dynamic>;
    if (loginData['data']?["token"] != null) {
      final token = loginData['data']!["token"] as String;
      //带token进入密码页面
      Navigator.pushNamed(
        context,
        RouteName.forgotPasswordReset,
        arguments: {'token': token},
      );
    } else {
      // 通知等待登录结果的调用者：登录失败
      TokenManager.completeLoginResult(false);
    }
  }
}
