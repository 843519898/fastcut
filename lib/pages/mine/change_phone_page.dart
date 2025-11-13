import 'package:flutter/material.dart';
import '../../components/kj_colors/kj_colors.dart';
import '../../../extension/kj_text_styles.dart';
import '../../../extension/kj_insets.dart';
import '../../../extension/kj_radius.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../../../services/common_service.dart';
import '../../../routes/route_name.dart';
import '../login/captcha_slider_dialog.dart'; //滑块
import '../../../config/app_env.dart';
import '../../pages/login/loginApi/login_api.dart';

/// 更换手机号页面 - 输入新手机号
class ChangePhonePage extends StatefulWidget {
  const ChangePhonePage({super.key, this.params, this.title});
  final String? title;
  final dynamic params;

  @override
  State<ChangePhonePage> createState() => _ChangePhonePageState();
}

class _ChangePhonePageState extends State<ChangePhonePage> {
  final TextEditingController _phoneController = TextEditingController();
  late String _casToken; // 旧手机号验证获取的casToken

  @override
  void initState() {
    super.initState();
    // 获取从旧手机号验证页面传递过来的casToken
    _casToken = widget.params?['casToken'] ?? '';
    print('ChangePhonePage接收到casToken: $_casToken');
  }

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
              child: Text('更换手机号', style: KJTextStyles.title),
            ),
            SizedBox(height: KJInsets.gap8),
            // 副标题
            Padding(
              padding: KJInsets.pagePadding,
              child: Text('输入要绑定的新手机号码', style: KJTextStyles.subtitle),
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
                    hintText: '请输入新手机号',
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
                          _sendChangePhoneCode();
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

  /// 发送更换手机号验证码
  Future<void> _sendChangePhoneCode() async {
    try {
      // 先检查手机号状态
      Fluttertoast.showToast(msg: '正在检查手机号状态...');

      final result = await checkPhoneStatus({
        'phone': _phoneController.text,
      });

      if (result is Map<String, dynamic>) {
        final errCode = result['errCode'] ?? result['code'] ?? -1;

        if (errCode == 0 && result['data'] != null) {
          final data = result['data'] as Map<String, dynamic>;
          final bindApple = data['bind_apple'] ?? 0;
          final bindWechat = data['bind_wechat'] ?? 0;
          final registration = data['registration'] ?? 0;

          // 检查是否有任何绑定
          if (bindApple != 0 || bindWechat != 0 || registration != 0) {
            // 手机号已被绑定，提示用户
            Fluttertoast.showToast(
              msg: '该手机号已经绑定，请更换手机号',
              toastLength: Toast.LENGTH_LONG,
              gravity: ToastGravity.CENTER,
            );
            return;
          }

          // 所有状态都为0，可以继续发送验证码
          final isSuccess = await _showCaptchaDialog();
          if (isSuccess) {
            // 滑块验证成功后，会在 _showCaptchaDialog 中处理后续逻辑
          }
        } else {
          final errMsg = result['errMsg'] ?? result['msg'] ?? '检查手机号状态失败';
          Fluttertoast.showToast(msg: errMsg);
        }
      } else {
        Fluttertoast.showToast(msg: '检查手机号状态失败，请重试');
      }
    } catch (e) {
      print('检查手机号状态异常: $e');
      Fluttertoast.showToast(msg: '检查手机号状态失败: $e');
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
            // 现在需要调用sendSms来获取场景号
            try {
              final result = await sendSms({
                'scene': 'change_mobile',
                'phone': _phoneController.text,
              });

              if (result is Map<String, dynamic>) {
                final errCode = result['errCode'] ?? -1;
                final data = result['data'] as String?;

                if (errCode == 0 && context.mounted) {
                  // 跳转到验证码输入页面
                  Navigator.pushNamed(
                    context,
                    RouteName.changePhoneCode,
                    arguments: {
                      'phone': _phoneController.text,
                      'number': data ?? '', // 场景号
                      'casToken': _casToken, // 传递casToken
                    },
                  );
                }
              }
            } catch (e) {
              print('获取场景号失败: $e');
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
}
