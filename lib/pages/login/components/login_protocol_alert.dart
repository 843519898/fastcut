import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import '../../../components/kj_colors/kj_colors.dart';

//登录页面引导用户确认协议
class LoginProtocolAlert extends StatelessWidget {
  final VoidCallback onAgree;
  final VoidCallback? onUserProtocol;
  final VoidCallback? onPrivacyPolicy;

  const LoginProtocolAlert({
    required this.onAgree,
    this.onUserProtocol,
    this.onPrivacyPolicy,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      insetPadding: EdgeInsets.symmetric(horizontal: 32),
      child: Container(
        width: 334,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 内容区
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 24, 12, 24),
              child: Column(
                children: [
                  Text(
                    '服务协议和隐私政策等指引',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF1D2129),
                      fontFamily: 'PingFang SC',
                    ),
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: 8),
                  RichText(
                    textAlign: TextAlign.center,
                    text: TextSpan(
                      text: '进入下一步前，请先阅读并同意蝉快剪的\n',
                      style: TextStyle(
                        fontSize: 14,
                        color: Color(0xFF626366),
                        height: 22 / 14,
                        fontFamily: 'PingFang SC',
                      ),
                      children: [
                        TextSpan(
                          text: '《用户协议》',
                          style: TextStyle(
                            color: KJColors.color_primary_1,
                            fontSize: 14,
                            fontFamily: 'PingFang SC',
                          ),
                          recognizer: TapGestureRecognizer()
                            ..onTap = onUserProtocol,
                        ),
                        TextSpan(text: ''),
                        TextSpan(
                          text: '《隐私政策》',
                          style: TextStyle(
                            color: KJColors.color_primary_1,
                            fontSize: 14,
                            fontFamily: 'PingFang SC',
                          ),
                          recognizer: TapGestureRecognizer()
                            ..onTap = onPrivacyPolicy,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: Color(0xFFE5E6EB)),
            SizedBox(
              height: 54,
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.only(
                        bottomLeft: Radius.circular(12),
                      ),
                      onTap: () => Navigator.of(context).pop(),
                      child: Center(
                        child: Text(
                          '不同意',
                          style: TextStyle(
                            fontSize: 16,
                            color: Color(0xFF99A0A8),
                            fontFamily: 'PingFang SC',
                          ),
                        ),
                      ),
                    ),
                  ),
                  Container(width: 1, height: 54, color: Color(0xFFE5E6EB)),
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.only(
                        bottomRight: Radius.circular(12),
                      ),
                      onTap: () {
                        Navigator.of(context).pop();
                        onAgree();
                      },
                      child: Center(
                        child: Text(
                          '同意',
                          style: TextStyle(
                            fontSize: 16,
                            color: KJColors.color_primary_1,
                            fontFamily: 'PingFang SC',
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
