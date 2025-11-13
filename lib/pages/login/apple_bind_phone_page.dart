import 'package:flutter/material.dart';
import '../../components/kj_colors/kj_colors.dart';
import '../../../extension/kj_text_styles.dart';
import '../../../extension/kj_insets.dart';
import '../../../extension/kj_radius.dart';
import '../../../routes/route_name.dart';

/// 找回密码页面
class AppleBindPhonePage extends StatefulWidget {
  const AppleBindPhonePage({super.key, this.params, this.title});
  final String? title;
  final dynamic params;

  @override
  State<AppleBindPhonePage> createState() => _AppleBindPhonePageState();
}

class _AppleBindPhonePageState extends State<AppleBindPhonePage> {
  final TextEditingController _phoneController = TextEditingController();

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
              child: Text('绑定手机号', style: KJTextStyles.title),
            ),
            SizedBox(height: KJInsets.gap8),
            // 副标题
            Padding(
              padding: KJInsets.pagePadding,
              child: Text('输入要绑定的手机号码', style: KJTextStyles.subtitle),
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
    Navigator.pushNamed(
      context,
      RouteName.appleBindPhoneCode,
      arguments: {
        'phone': _phoneController.text,
        'state': widget.params['state']
      },
    );
  }
}
