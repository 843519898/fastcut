import 'package:flutter/material.dart';
import '../../components/kj_colors/kj_colors.dart';
import '../../../extension/kj_text_styles.dart';
import '../../../extension/kj_insets.dart';
import '../../../extension/kj_radius.dart';
import '../../pages/login/loginApi/login_api.dart';
import 'captcha_slider_dialog.dart'; //滑块
import 'package:fluttertoast/fluttertoast.dart';
import 'package:flutter_module/config/app_env.dart';
import '../../../routes/route_name.dart';

/// 找回密码页面
class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key, this.params, this.title});
  final String? title;
  final dynamic params;

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final TextEditingController _phoneController = TextEditingController();
  String _ticket = ''; // 保存滑块验证票据

  bool get isPhoneValid =>
      _phoneController.text.length == 11 &&
      RegExp(r'^\d{11}$').hasMatch(_phoneController.text);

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
              child: GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Row(
                  children: [
                    Icon(
                      Icons.arrow_back_ios,
                      size: 18,
                      color: KJColors.color_gray_text_2,
                    ),
                    Text('', style: KJTextStyles.nav),
                  ],
                ),
              ),
            ),
            SizedBox(height: 40),
            // 标题
            Padding(
              padding: KJInsets.pagePadding,
              child: Text('重置密码', style: KJTextStyles.title),
            ),
            SizedBox(height: KJInsets.gap8),
            // 副标题
            Padding(
              padding: KJInsets.pagePadding,
              child: Text('输入要重置密码的手机号码', style: KJTextStyles.subtitle),
            ),
            SizedBox(height: KJInsets.gap26),
            // 手机号输入框
            Padding(
              padding: KJInsets.pagePadding,
              child: Container(
                height: 52,
                decoration: BoxDecoration(
                  color: KJColors.color_gray_fill_6,
                  borderRadius: KJRadius.r12,
                ),
                child: TextField(
                  controller: _phoneController,
                  maxLength: 11,
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    errorBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                    hintText: '请输入手机号',
                    hintStyle: KJTextStyles.inputHint,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: KJInsets.gap16,
                      vertical: KJInsets.gap16,
                    ),
                    counterText: '',
                  ),
                  keyboardType: TextInputType.phone,
                  style: KJTextStyles.input,
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ),
            SizedBox(height: KJInsets.gap32),
            // 下一步按钮
            Padding(
              padding: KJInsets.pagePadding,
              child: SizedBox(
                width: double.infinity,
                height: 49,
                child: ElevatedButton(
                  onPressed: isPhoneValid
                      ? () {
                          sendCodeButtonAction();
                        }
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isPhoneValid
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

  Future<void> sendCodeButtonAction() async {
    final isSuccess = await _showCaptchaDialog();
    if (isSuccess) {
      if (mounted) {
        Navigator.pushNamed(
          context,
          RouteName.forgotPasswordCode,
          arguments: {
            'phone': _phoneController.text,
            'ticket': _ticket, // 传递 ticket
          },
        );
      }
    }
  }

  Future<bool> _showCaptchaDialog() async {
    // 保存当前上下文，避免在异步回调中使用可能失效的context
    final BuildContext dialogContext = context;
    try {
      if (!mounted) return false; // 关键检查
      // 显示滑块验证对话框并等待结果
      final bool? isVerified = await showDialog<bool>(
        context: dialogContext,
        barrierDismissible: false,
        builder: (context) => CaptchaSliderDialog(
          url: AppEnv.captchaBaseUrl,
          onVerify: (ticket) async {
            print('获取到ticket: $ticket');
            _ticket = ticket; // 保存 ticket
            try {
              final model = await CASApi.fetchSendCodeFor(
                action: 'authorize',
                mobile: _phoneController.text,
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
}
