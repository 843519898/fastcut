import 'package:flutter/material.dart';
import '../../components/kj_colors/kj_colors.dart';
import '../../../extension/kj_text_styles.dart';
import '../../../extension/kj_insets.dart';
import '../../../extension/kj_radius.dart';
import '../../components/custom_icons/kj_icons.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../../pages/login/loginApi/login_api.dart';
import '../../../routes/route_name.dart';
import '../../../services/common_service.dart';
import 'package:crypto/crypto.dart';
import 'dart:convert';

class ForgotPasswordResetPage extends StatefulWidget {
  final dynamic params;

  const ForgotPasswordResetPage({
    super.key,
    this.params,
  });

  @override
  State<ForgotPasswordResetPage> createState() =>
      _ForgotPasswordResetPageState();
}

class _ForgotPasswordResetPageState extends State<ForgotPasswordResetPage> {
  final TextEditingController _pwdController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();
  bool _obscurePwd = true;
  bool _obscureConfirm = true;

  late String _token;

  @override
  void initState() {
    super.initState();
    _token = widget.params["token"];
  }

  bool get isPwdValid =>
      _pwdController.text.length >= 6 && _pwdController.text.length <= 16;

  bool get isConfirmValid =>
      _confirmController.text.length >= 6 &&
      _confirmController.text.length <= 16;

  bool get isButtonEnabled =>
      isPwdValid &&
      isConfirmValid &&
      _pwdController.text == _confirmController.text;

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
              child: Text('重置密码', style: KJTextStyles.title),
            ),
            SizedBox(height: KJInsets.gap8),
            // 副标题
            Padding(
              padding: KJInsets.pagePadding,
              child: Text('请输入6-16位密码，支持数字及符号', style: KJTextStyles.subtitle),
            ),
            SizedBox(height: KJInsets.gap26),
            // 新密码输入框
            Padding(
              padding: KJInsets.pagePadding,
              child: Container(
                height: 52,
                decoration: BoxDecoration(
                  color: KJColors.color_gray_fill_6,
                  borderRadius: KJRadius.r12,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _pwdController,
                        obscureText: _obscurePwd,
                        maxLength: 16,
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          errorBorder: InputBorder.none,
                          disabledBorder: InputBorder.none,
                          hintText: '请输入新密码',
                          hintStyle: KJTextStyles.inputHint,
                          counterText: '',
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: KJInsets.gap16,
                            vertical: KJInsets.gap16,
                          ),
                        ),
                        style: KJTextStyles.input,
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => setState(() => _obscurePwd = !_obscurePwd),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: SvgPicture.asset(
                          _obscurePwd ? KJIcons.eyeClosed : KJIcons.eyeOpen,
                          width: 20,
                          height: 20,
                          color: _obscurePwd
                              ? KJColors.color_gray_text_5
                              : KJColors.color_primary_1,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: KJInsets.gap16),
            // 确认密码输入框
            Padding(
              padding: KJInsets.pagePadding,
              child: Container(
                height: 52,
                decoration: BoxDecoration(
                  color: KJColors.color_gray_fill_6,
                  borderRadius: KJRadius.r12,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _confirmController,
                        obscureText: _obscureConfirm,
                        maxLength: 16,
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          errorBorder: InputBorder.none,
                          disabledBorder: InputBorder.none,
                          hintText: '请再次输入新密码',
                          hintStyle: KJTextStyles.inputHint,
                          counterText: '',
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: KJInsets.gap16,
                            vertical: KJInsets.gap16,
                          ),
                        ),
                        style: KJTextStyles.input,
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => setState(
                        () => _obscureConfirm = !_obscureConfirm,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: SvgPicture.asset(
                          _obscureConfirm ? KJIcons.eyeClosed : KJIcons.eyeOpen,
                          width: 20,
                          height: 20,
                          color: _obscureConfirm
                              ? KJColors.color_gray_text_5
                              : KJColors.color_primary_1,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: 40),
            // 完成按钮
            Padding(
              padding: KJInsets.pagePadding,
              child: SizedBox(
                width: double.infinity,
                height: 49,
                child: ElevatedButton(
                  onPressed: isButtonEnabled
                      ? () async {
                          if (!mounted) return;
                          await _resetPassword();
                        }
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isButtonEnabled
                        ? KJColors.color_gray_fill_9
                        : KJColors.color_gray_fill_4,
                    foregroundColor: KJColors.color_white_text_7,
                    shape: RoundedRectangleBorder(borderRadius: KJRadius.r24),
                    elevation: 0,
                    textStyle: KJTextStyles.button,
                  ),
                  child: Text('完成'),
                ),
              ),
            ),
            const Spacer(),
          ],
        ),
      ),
    );
  }

  /// 重置密码方法，参考_bindPhoneAndApple的实现
  Future<void> _resetPassword() async {
    try {
      // 显示加载提示
      Fluttertoast.showToast(msg: '正在重置密码...');

      // 对密码进行MD5加密
      final bytes = utf8.encode(_pwdController.text);
      final digest = md5.convert(bytes);
      final encryptedPassword = digest.toString();

      // 调用重置密码接口
      final result = await resetForgetPassword({
        'token': _token,
        'password': encryptedPassword,
      });

      print('重置密码返回: $result');

      // 检查返回结果
      if (result is Map<String, dynamic>) {
        final errCode = result['errCode'] ?? result['code'] ?? -1;
        final errMsg = result['errMsg'] ?? result['msg'] ?? '重置失败';

        if (errCode == 0 || errCode == 200) {
          // 重置成功
          print('密码重置成功');
          Fluttertoast.showToast(msg: '密码重置成功');

          if (!mounted) return;
          Navigator.of(context)
              .popUntil((route) => route.settings.name == RouteName.appMain);
        } else {
          // 重置失败
          print('密码重置失败: $errMsg');
          Fluttertoast.showToast(msg: errMsg);
        }
      } else {
        print('密码重置返回数据格式错误');
        Fluttertoast.showToast(msg: '重置失败，返回数据格式错误');
      }
    } catch (e) {
      print('密码重置异常: $e');
      Fluttertoast.showToast(msg: '重置失败: $e');
    }
  }
}
