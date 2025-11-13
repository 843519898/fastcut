import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter/gestures.dart';
import '../../components/kj_colors/kj_colors.dart';
import '../../../../services/common_service.dart'; // 接口
import 'package:provider/provider.dart';

import '../../../extension/kj_text_styles.dart';
import '../../../extension/kj_insets.dart';
import '../../../extension/kj_radius.dart';
import '../../components/custom_icons/kj_icons.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../../pages/login/loginApi/login_api.dart';
import '../../../routes/route_name.dart';
import 'components/login_protocol_alert.dart';
import 'captcha_slider_dialog.dart'; //滑块
import 'package:fluttertoast/fluttertoast.dart';
import 'dart:async';
import '../../utils/tool/token_manager.dart';
import '../../../routes/route_name.dart';
import '../../components/toolwebs/webview_page.dart';
import '../../../config/app_env.dart';
import 'package:flutter_module/utils/track_event.dart';

//登录页面
class LoginPage extends StatefulWidget {
  const LoginPage({super.key, this.params, this.title});
  final String? title;
  final dynamic params;
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  bool agree = false;
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _codeController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool isPasswordLogin = false;
  bool isObscure = true;
  bool _isLoading = false; // 添加loading状态
  int _seconds = 0;
  Timer? _timer;
  bool get isPhoneValid =>
      _phoneController.text.length == 11 &&
      RegExp(r'^\d{11}$').hasMatch(_phoneController.text);
  bool get isCodeValid =>
      _codeController.text.length >= 6 &&
      RegExp(r'^\d{6,}$').hasMatch(_codeController.text);

  @override
  Widget build(BuildContext context) {
    return PopScope(
      onPopInvoked: (didPop) {
        if (didPop) {
          // 用户通过系统返回按钮退出，通知等待的调用者登录失败
          TokenManager.completeLoginResult(false);
        }
      },
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: KJColors.color_gray_fill_8,
        body: SafeArea(
          child: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 导航栏
                  Padding(
                    padding: KJInsets.pagePadding.copyWith(top: 12, bottom: 0),
                    child: Row(
                      children: [
                        GestureDetector(
                          onTap: () {
                            // 通知等待登录结果的调用者：用户取消登录
                            TokenManager.completeLoginResult(false);
                            if (mounted) {
                              Navigator.pop(context);
                            }
                          },
                          child: Text('取消', style: KJTextStyles.nav),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: KJInsets.gap38),
                  // 标题
                  Padding(
                    padding: KJInsets.pagePadding,
                    child: Text('手机号登录', style: KJTextStyles.title),
                  ),
                  SizedBox(height: KJInsets.gap8),
                  // 副标题
                  Padding(
                    padding: KJInsets.pagePadding,
                    child: Text('未注册的手机号将自动完成注册', style: KJTextStyles.subtitle),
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
                          hintText: '请输入你的手机号码',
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
                  SizedBox(height: KJInsets.gap16),
                  // 密码登录/验证码登录输入区
                  if (isPasswordLogin)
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
                                controller: _passwordController,
                                obscureText: isObscure,
                                decoration: InputDecoration(
                                  border: InputBorder.none,
                                  hintText: '请输入密码',
                                  hintStyle: KJTextStyles.inputHint,
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: KJInsets.gap16,
                                    vertical: KJInsets.gap16,
                                  ),
                                ),
                                style: KJTextStyles.input,
                              ),
                            ),
                            GestureDetector(
                              onTap: () {
                                setState(() {
                                  isObscure = !isObscure;
                                });
                              },
                              child: Padding(
                                padding: EdgeInsets.symmetric(horizontal: 8),
                                child: SvgPicture.asset(
                                  isObscure
                                      ? KJIcons.eyeClosed
                                      : KJIcons.eyeOpen,
                                  width: 20,
                                  height: 20,
                                ),
                              ),
                            ),
                            GestureDetector(
                              onTap: () {
                                Navigator.pushNamed(
                                    context, RouteName.forgotPassword);
                              },
                              child: Padding(
                                padding: EdgeInsets.only(right: 12),
                                child: Text('忘记密码?', style: KJTextStyles.link),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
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
                                controller: _codeController,
                                decoration: InputDecoration(
                                  border: InputBorder.none,
                                  hintText: '请输入验证码',
                                  hintStyle: KJTextStyles.inputHint,
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: KJInsets.gap16,
                                    vertical: KJInsets.gap16,
                                  ),
                                ),
                                keyboardType: TextInputType.number,
                                style: KJTextStyles.input,
                                onChanged: (_) => setState(() {}),
                              ),
                            ),
                            TextButton(
                              onPressed: (isPhoneValid && _seconds == 0)
                                  ? _onGetCode
                                  : null,
                              style: TextButton.styleFrom(
                                foregroundColor: KJColors.color_primary_1,
                                textStyle: KJTextStyles.codeBtn,
                              ),
                              child: _seconds > 0
                                  ? Text('$_seconds秒后重试')
                                  : Text('获取验证码'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  SizedBox(height: KJInsets.gap32),
                  // 登录按钮
                  Padding(
                    padding: KJInsets.pagePadding,
                    child: SizedBox(
                      width: double.infinity,
                      height: 49,
                      child: ElevatedButton(
                        onPressed: _isLoading
                            ? null
                            : (isPhoneValid && isCodeValid)
                                ? _onLogin
                                : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor:
                              (isPhoneValid && isCodeValid && !_isLoading)
                                  ? KJColors.color_gray_fill_9
                                  : KJColors.color_primary_3,
                          foregroundColor: KJColors.color_white_text_7,
                          shape: RoundedRectangleBorder(
                            borderRadius: KJRadius.r24,
                          ),
                          elevation: 0,
                          textStyle: KJTextStyles.button,
                        ),
                        child: _isLoading
                            ? SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    KJColors.color_white_text_7,
                                  ),
                                ),
                              )
                            : Text('登录'),
                      ),
                    ),
                  ),
                  SizedBox(height: KJInsets.gap16),
                  // 密码登录/注册
                  Padding(
                    padding: KJInsets.pagePadding,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Spacer(),
                        //验证码登录切换
                        // GestureDetector(
                        //   onTap: () {
                        //     setState(() {
                        //       isPasswordLogin = !isPasswordLogin;
                        //     });
                        //   },
                        //   child: Text(
                        //     isPasswordLogin ? '验证码登录' : '密码登录',
                        //     style: KJTextStyles.link,
                        //   ),
                        // ),
                        // Row(
                        //   children: [
                        //     Text('没有账号？', style: KJTextStyles.subtitle),
                        //     SizedBox(width: 4),
                        //     GestureDetector(
                        //       onTap: () {
                        //         print('注册点击');
                        //       },
                        //       child: Text('注册', style: KJTextStyles.linkOrange),
                        //     ),
                        //   ],
                        // ),
                      ],
                    ),
                  ),
                  Spacer(),
                  // 第三方登录
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      GestureDetector(
                        onTap: () {
                          print('微信登录');
                        },
                        child: _buildCircleIcon(KJIcons.wechat),
                      ),
                      SizedBox(width: KJInsets.gap32),
                      GestureDetector(
                        onTap: () {
                          print('Apple登录');
                        },
                        child: _buildCircleIcon(KJIcons.apple),
                      ),
                    ],
                  ),
                  SizedBox(height: KJInsets.gap32),
                  // 协议勾选
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Spacer(),
                      GestureDetector(
                        onTap: () {
                          setState(() {
                            agree = !agree;
                          });
                        },
                        child: Icon(
                          agree
                              ? Icons.check_circle
                              : Icons.radio_button_unchecked,
                          color: agree
                              ? KJColors.color_gray_fill_2
                              : KJColors.color_gray_text_6,
                          size: 18,
                        ),
                      ),
                      SizedBox(width: 8),
                      Text.rich(
                        TextSpan(
                          text: '我已阅读并同意',
                          style: KJTextStyles.protocol,
                          children: [
                            TextSpan(
                              text: '《用户协议》',
                              style: KJTextStyles.protocolLink,
                              recognizer: TapGestureRecognizer()
                                ..onTap = () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (context) => WebViewPage(
                                        url:
                                            'https://h5app.chanxuan.com/h5/kj/user',
                                        title: '用户协议',
                                      ),
                                    ),
                                  );
                                },
                            ),
                            TextSpan(
                              text: '《隐私政策》',
                              style: KJTextStyles.protocolLink,
                              recognizer: TapGestureRecognizer()
                                ..onTap = () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (context) => WebViewPage(
                                        url:
                                            'https://h5app.chanxuan.com/h5/kj/privacy',
                                        title: '隐私政策',
                                      ),
                                    ),
                                  );
                                },
                            ),
                          ],
                        ),
                      ),
                      Spacer(),
                    ],
                  ),
                  SizedBox(height: KJInsets.gap24),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCircleIcon(String asset) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: KJColors.color_gray_fill_8,
        border: Border.all(color: KJColors.color_gray_fill_5),
        shape: BoxShape.circle,
      ),
      child: Center(child: SvgPicture.asset(asset, width: 28, height: 28)),
    );
  }

  void _onGetCode() {
    if (!agree) {
      showDialog(
        context: context,
        builder: (_) => LoginProtocolAlert(
          onAgree: () {
            setState(() => agree = true);
            _onGetCode();
          },
          onUserProtocol: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => WebViewPage(
                  url: 'https://h5app.chanxuan.com/h5/kj/user',
                  title: '用户协议',
                ),
              ),
            );
          },
          onPrivacyPolicy: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => WebViewPage(
                  url: 'https://h5app.chanxuan.com/h5/kj/privacy',
                  title: '隐私政策',
                ),
              ),
            );
          },
        ),
      );
      return;
    }
    print('获取验证码');
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => CaptchaSliderDialog(
        url: AppEnv.captchaBaseUrl,
        onVerify: (ticket) {
          // 校验成功回调
          print('获取到ticket: $ticket');
          CASApi.fetchSendCodeFor(
            action: 'authorizeWithRegister',
            mobile: _phoneController.text,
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
  }

  void _onLogin() async {
    if (!agree) {
      showDialog(
        context: context,
        builder: (_) => LoginProtocolAlert(
          onAgree: () {
            setState(() => agree = true);
            _onLogin();
          },
          onUserProtocol: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => WebViewPage(
                  url: 'https://h5app.chanxuan.com/h5/kj/user',
                  title: '用户协议',
                ),
              ),
            );
          },
          onPrivacyPolicy: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => WebViewPage(
                  url: 'https://h5app.chanxuan.com/h5/kj/privacy',
                  title: '隐私政策',
                ),
              ),
            );
          },
        ),
      );
      return;
    }
    print('登录');
    setState(() {
      _isLoading = true;
    });

    try {
      final res = await CASApi.login(
        mobile: _phoneController.text,
        code: isPasswordLogin ? null : _codeController.text,
        password: isPasswordLogin ? _passwordController.text : null,
        isPasswordLogin: isPasswordLogin,
      );
      print(
        '登录返回: code=${res.code}, msg=${res.msg}, token=${res.data?.token}, expire_time=${res.data?.expireTime},rid=${res.rid}',
      );

      final loginRes = await casLogin({
        'appid': 10066,
        'grant_type': isPasswordLogin ? 'password' : 'code',
        'mobile': _phoneController.text,
        'device': 'IOS',
        if (isPasswordLogin)
          'password': _passwordController.text
        else
          'code': _codeController.text,
      });

      final loginData = loginRes as Map<String, dynamic>;
      if (loginData['data']?["token"] != null) {
        print('登录成功');
        // 1. 存储token到本地
        final token = loginData['data']!["token"] as String;
        await TokenManager.saveToken(token);
        // 3. 获取用户信息并存储user_bind_id
        // final userInfoRes = await AutoAPI().fetchUserInfo(
        //   hostType: HostType.bichat,
        // );
        // if (userInfoRes != null) {
        //   // TokenManager.saveUserInfo(userInfoMap);
        // }
        // 通过ViewModel通知WebView页面刷新token
        try {
          // final viewModel = Provider.of<AIInputViewModel>(
          //   context,
          //   listen: false,
          // );
          // viewModel.triggerTokenRefresh();
          print('已通过ViewModel触发token刷新');
        } catch (e) {
          print('通过ViewModel触发token刷新失败: $e');
        }

        // 通知等待登录结果的调用者：登录成功
        //加延迟，确保比token设置的慢，不然直接发送给H5会导致重复弹出登录
        await Future.delayed(const Duration(milliseconds: 1000));
        TokenManager.completeLoginResult(true);

        //  跳转主页
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
          Navigator.pop(context);
        }
      } else {
        print('登录失败');

        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }

        // 通知等待登录结果的调用者：登录失败
        TokenManager.completeLoginResult(false);

        //onErrorCode处理部分失败逻辑，
      }
    } catch (e) {
      print('登录异常: $e');

      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }

      // 通知等待登录结果的调用者：登录失败
      TokenManager.completeLoginResult(false);
    }
  }

  void _startCountdown() {
    setState(() {
      _seconds = 60;
    });
    _timer?.cancel();
    _timer = Timer.periodic(Duration(seconds: 1), (timer) {
      if (_seconds == 1) {
        timer.cancel();
        setState(() {
          _seconds = 0;
        });
      } else {
        setState(() {
          _seconds--;
        });
      }
    });
  }

  @override
  void initState() {
    super.initState();
    Map page = {
      'page': 'login'
    };
    TrackEvent.report('LoginPage', 'View', '', page.toString(), '{}');
  }

  @override
  void dispose() {
    _timer?.cancel();
    // 取消登录等待，避免资源泄漏
    TokenManager.cancelLoginWait();
    super.dispose();
  }
}
