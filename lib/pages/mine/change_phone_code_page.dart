import 'package:flutter/material.dart';
import 'package:pinput/pinput.dart';
import '../../components/kj_colors/kj_colors.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../../../extension/kj_text_styles.dart';
import '../../../extension/kj_insets.dart';
import '../../../extension/kj_radius.dart';
import '../../../services/common_service.dart';
import '../../pages/login/loginApi/login_api.dart';
import 'package:provider/provider.dart';
import '../../provider/user_provider.dart';
import '../../routes/route_name.dart';

/// 更换手机号验证码页面
class ChangePhoneCodePage extends StatefulWidget {
  final dynamic params;

  const ChangePhoneCodePage({super.key, this.params});
  @override
  State<ChangePhoneCodePage> createState() => _ChangePhoneCodePageState();
}

class _ChangePhoneCodePageState extends State<ChangePhoneCodePage> {
  final TextEditingController _codeController = TextEditingController();
  int _seconds = 60;
  late String _newPhone;
  late String _maskedPhone;
  late String _number; // 场景号
  late String _casToken; // 旧手机号验证获取的casToken

  @override
  void initState() {
    super.initState();
    _newPhone = widget.params["phone"];
    _number = widget.params["number"];
    _casToken = widget.params["casToken"] ?? '';
    _maskedPhone = _maskPhone(widget.params["phone"]);
    print('ChangePhoneCodePage接收到casToken: $_casToken');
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
            // 完成按钮
            Padding(
              padding: KJInsets.pagePadding,
              child: SizedBox(
                width: double.infinity,
                height: 49,
                child: ElevatedButton(
                  onPressed: isCodeValid
                      ? () {
                          _executeChangePhone();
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

  /// 重新发送验证码
  Future<void> _resendCode() async {
    try {
      Fluttertoast.showToast(msg: '正在重新发送验证码...');

      final result = await sendSms({
        'scene': 'change_mobile',
        'phone': _newPhone,
      });

      if (result is Map<String, dynamic>) {
        final errCode = result['errCode'] ?? -1;
        final errMsg = result['errMsg'] ?? '发送失败';
        final data = result['data'] as String?;

        if (errCode == 0) {
          setState(() {
            _number = data ?? '';
          });
          Fluttertoast.showToast(msg: '验证码发送成功');
          _startCountdown();
        } else {
          Fluttertoast.showToast(msg: errMsg);
        }
      }
    } catch (e) {
      Fluttertoast.showToast(msg: '发送失败: $e');
    }
  }

  /// 执行更换手机号，参考_bindPhoneAndApple的实现
  Future<void> _executeChangePhone() async {
    try {
      Fluttertoast.showToast(msg: '正在更换手机号...');

      // 检查是否有有效的casToken
      if (_casToken.isEmpty) {
        Fluttertoast.showToast(msg: '验证token无效，请重新验证');
        return;
      }

      print('使用casToken执行更换手机号: $_casToken');

      // 调用更换手机号接口
      final result = await changePhone({
        'new_phone': _newPhone,
        'number': _number, // 第一步返回的场景号
        'code': _codeController.text,
        'token': _casToken, // 使用真实的casToken
      });

      print('更换手机号返回: $result');

      // 检查返回结果
      if (result is Map<String, dynamic>) {
        final errCode = result['errCode'] ?? result['code'] ?? -1;
        final errMsg = result['errMsg'] ?? result['msg'] ?? '更换失败';

        if (errCode == 0 || errCode == 200) {
          // 更换成功
          print('手机号更换成功');
          Fluttertoast.showToast(msg: '手机号更换成功');

          // 更新UserProvider中的手机号信息
          await _updateUserPhoneInfo();
          // 返回到设置页面 - 清空路由栈
          if (mounted) {
            // 类似于normal_login_page.dart的处理方式
            // 先返回到绑定手机号页面，再返回到登录页面，最后返回到调用登录的页面
            Navigator.of(context)
                .popUntil((route) => route.settings.name == RouteName.appMain);
          }
        } else {
          // 更换失败
          print('手机号更换失败: $errMsg');
          Fluttertoast.showToast(msg: errMsg);
        }
      } else {
        print('更换手机号返回数据格式错误');
        Fluttertoast.showToast(msg: '更换失败，返回数据格式错误');
      }
    } catch (e) {
      print('更换手机号异常: $e');
      Fluttertoast.showToast(msg: '更换失败: $e');
    }
  }

  /// 更新用户手机号信息
  Future<void> _updateUserPhoneInfo() async {
    try {
      if (mounted) {
        final userProvider = Provider.of<UserProvider>(context, listen: false);
        final currentInfo = Map<String, dynamic>.from(userProvider.userInfo);

        // 更新手机号
        currentInfo['mobile'] = _newPhone;
        currentInfo['phone'] = _newPhone;

        await userProvider.updateUserInfo(currentInfo);
        print('用户手机号信息更新成功');
      }
    } catch (e) {
      print('更新用户手机号信息失败: $e');
    }
  }
}
