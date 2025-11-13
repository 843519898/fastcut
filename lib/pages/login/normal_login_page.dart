import 'package:flutter_module/config/app_env.dart';
import '../../components/kj_colors/kj_colors.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter/gestures.dart';
import 'components/login_protocol_alert.dart';
import 'captcha_slider_dialog.dart'; //滑块
import '../../components/custom_icons/kj_icons.dart';
import '../../components/toolwebs/webview_page.dart';
import '../../extension/kj_text_styles.dart';
import '../../extension/kj_insets.dart';
import '../../extension/kj_radius.dart';
import 'service/login_manager.dart';
import 'service/wechat_login_service.dart';
import 'service/apple_login_service.dart';
import '../../../routes/route_name.dart';
import '../../pages/login/loginApi/login_api.dart';
import '../../../services/common_service.dart';
import '../../provider/user_provider.dart';
import 'package:provider/provider.dart';
import '../../../utils/tool/token_manager.dart';

/// 正常登录页面
/// 包含手机号登录、密码登录和第三方登录功能
class NormalLoginPage extends StatefulWidget {
  const NormalLoginPage({super.key, this.params, this.title});
  final String? title;
  final dynamic params;

  @override
  State<NormalLoginPage> createState() => _NormalLoginPageState();
}

class _NormalLoginPageState extends State<NormalLoginPage> {
  bool agree = false;
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _codeController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool isPasswordLogin = false;
  bool isObscure = true;
  int _seconds = 0;
  Timer? _timer;

  bool get isPhoneValid =>
      _phoneController.text.length == 11 &&
      RegExp(r'^\d{11}$').hasMatch(_phoneController.text);
  bool get isCodeValid =>
      _codeController.text.length >= 6 &&
      RegExp(r'^\d{6,}$').hasMatch(_codeController.text);
  bool get isPasswordValid => _passwordController.text.length >= 6;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: KJColors.color_gray_fill_8,
      body: GestureDetector(
        onTap: () {
          // 点击空白区域收起键盘
          FocusScope.of(context).unfocus();
        },
        behavior: HitTestBehavior.opaque,
        child: SafeArea(
          child: Stack(
            children: [
              SizedBox(
                width: double.infinity,
                height: double.infinity,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 导航栏
                    Padding(
                      padding:
                          KJInsets.pagePadding.copyWith(top: 12, bottom: 0),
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
                    SizedBox(height: KJInsets.gap38),
                    // 标题
                    Padding(
                      padding: KJInsets.pagePadding,
                      child: Text(
                        isPasswordLogin ? '密码登录' : '手机号登录',
                        style: KJTextStyles.title,
                      ),
                    ),
                    SizedBox(height: KJInsets.gap8),
                    // 副标题
                    Padding(
                      padding: KJInsets.pagePadding,
                      child:
                          Text('你未注册的手机号将自动完成注册', style: KJTextStyles.subtitle),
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
                                    enabledBorder: InputBorder.none,
                                    focusedBorder: InputBorder.none,
                                    errorBorder: InputBorder.none,
                                    disabledBorder: InputBorder.none,
                                    hintText: '请输入密码',
                                    hintStyle: KJTextStyles.inputHint,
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
                                onTap: () {
                                  setState(() {
                                    isObscure = !isObscure;
                                  });
                                },
                                child: Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 8),
                                  child: SvgIcon(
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
                                  child:
                                      Text('忘记密码?', style: KJTextStyles.link),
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
                                    enabledBorder: InputBorder.none,
                                    focusedBorder: InputBorder.none,
                                    errorBorder: InputBorder.none,
                                    disabledBorder: InputBorder.none,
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
                          onPressed: _canLogin() ? _onLogin : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _canLogin()
                                ? KJColors.color_gray_fill_9
                                : KJColors.color_primary_3,
                            foregroundColor: KJColors.color_white_text_7,
                            shape: RoundedRectangleBorder(
                              borderRadius: KJRadius.r24,
                            ),
                            elevation: 0,
                            textStyle: KJTextStyles.button,
                          ),
                          child: Text('登录'),
                        ),
                      ),
                    ),
                    SizedBox(height: KJInsets.gap16),
                    // 登录方式切换和注册
                    Padding(
                      padding: KJInsets.pagePadding,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          GestureDetector(
                            onTap: () {
                              setState(() {
                                isPasswordLogin = !isPasswordLogin;
                              });
                            },
                            child: Text(
                              isPasswordLogin ? '验证码登录' : '密码登录',
                              style: KJTextStyles.link,
                            ),
                          )
                        ],
                      ),
                    ),
                    Expanded(child: Container()),
                    // 第三方登录区域
                    Column(
                      children: [
                        // 分割线
                        Padding(
                          padding: KJInsets.pagePadding,
                          child: Row(
                            children: [
                              Expanded(
                                child: Container(
                                  height: 1,
                                  color: KJColors.color_gray_fill_5,
                                ),
                              ),
                              Padding(
                                padding: EdgeInsets.symmetric(horizontal: 16),
                                child: Text(
                                  '其他登录方式',
                                  style: KJTextStyles.subtitle,
                                ),
                              ),
                              Expanded(
                                child: Container(
                                  height: 1,
                                  color: KJColors.color_gray_fill_5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: KJInsets.gap16),
                        // 第三方登录图标
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            GestureDetector(
                              onTap: _onWechatLogin,
                              child: _buildCircleIcon(KJIcons.wechat),
                            ),
                            // iOS平台不显示Apple登录
                            if (Platform.isIOS) ...[
                              SizedBox(width: KJInsets.gap32),
                              GestureDetector(
                                onTap: _onAppleLogin,
                                child: _buildCircleIcon(KJIcons.apple),
                              ),
                            ],
                          ],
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

  bool _canLogin() {
    if (isPasswordLogin) {
      return isPhoneValid && isPasswordValid;
    } else {
      return isPhoneValid && isCodeValid;
    }
  }

  void _onGetCode() {
    if (!agree) {
      _showProtocolAlert();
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
          }).catchError((error) {
            Navigator.of(context).pop(); // 确保弹窗关闭
            Fluttertoast.showToast(
              msg: '发送失败，请重试',
              toastLength: Toast.LENGTH_SHORT,
              gravity: ToastGravity.CENTER,
              backgroundColor: Colors.black87,
              textColor: Colors.white,
              fontSize: 16.0,
            );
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
      _showProtocolAlert();
      return;
    }

    print('开始登录');
    _showLoading('登录验证中...');

    try {
      bool success = false;

      if (isPasswordLogin) {
        // 密码登录
        success = await _performPasswordLogin(
          mobile: _phoneController.text,
          password: _passwordController.text,
        );
      } else {
        // 短信验证码登录
        success = await _performSmsLogin(
          mobile: _phoneController.text,
          code: _codeController.text,
        );
      }

      // 只有在登录完全成功（包括获取用户数据）后才关闭页面
      if (success) {
        Navigator.pop(context);
      }
    } catch (e) {
      _hideLoading();
      print('登录异常: $e');
      _showErrorToast('登录发生异常');
    }
  }

  /// 执行密码登录
  Future<bool> _performPasswordLogin({
    required String mobile,
    required String password,
  }) async {
    try {
      // 先验证账号密码
      _showLoading('验证账号密码...');
      final res = await CASApi.login(
        mobile: mobile,
        code: null,
        password: password,
        isPasswordLogin: true,
      );

      if (res.code == 0 || res.code == 200) {
        _showLoading('获取用户信息...');
        // 验证成功后，交换token并获取用户信息
        return await LoginManager()
            .exchangeToken(res.data?.token ?? '', LoginType.password);
      } else {
        _hideLoading();
        _showErrorToast(res.msg ?? '账号或密码错误');
        return false;
      }
    } catch (e) {
      _hideLoading();
      print('密码登录异常: $e');
      _showErrorToast('登录异常，请稍后重试');
      return false;
    }
  }

  /// 执行短信验证码登录
  Future<bool> _performSmsLogin({
    required String mobile,
    required String code,
  }) async {
    try {
      final res = await CASApi.login(
        mobile: mobile,
        code: code,
        password: null,
        isPasswordLogin: false,
      );

      if (res.code == 0 || res.code == 200) {
        _showLoading('获取用户信息...');
        // 验证成功后，交换token并获取用户信息
        return await LoginManager()
            .exchangeToken(res.data?.token ?? '', LoginType.smsCode);
      } else {
        _hideLoading();
        _showErrorToast(res.msg ?? '验证码错误或已过期');
        return false;
      }
    } catch (e) {
      _hideLoading();
      print('短信登录异常: $e');
      _showErrorToast('登录异常，请稍后重试');
      return false;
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

  /// 微信登录
  void _onWechatLogin() async {
    if (!agree) {
      _showProtocolAlert();
      return;
    }

    try {
      // 显示加载状态
      _showLoading('微信授权中...');

      // 初始化并执行微信登录
      final wechatService = WechatLoginService();
      await wechatService.initWechatSdk();

      // 发起微信登录（新版本会自动完成整个登录流程）
      await wechatService.login();

      final res = await getUserInfo();
      res as Map;
      final userProvider = Provider.of<UserProvider>(context, listen: false);

      // 存储token到本地
      await TokenManager.saveToken(res['data']['token'] ?? '');

      await userProvider.updateUserInfo(res['data']);

      // 登录成功，隐藏加载状态
      _hideLoading();
    } catch (e) {
      _hideLoading();
      print('微信登录异常: $e');
      _showErrorToast('微信登录异常，请稍后重试');
    }
  }

  /// Apple登录
  void _onAppleLogin() async {
    if (!agree) {
      _showProtocolAlert();
      return;
    }

    try {
      // 显示加载状态
      _showLoading('Apple授权中...');

      // 初始化并执行Apple登录
      final appleService = AppleLoginService();

      // 发起Apple登录（新版本会自动完成整个登录流程）
      await appleService.login();

      // 登录成功，隐藏加载状态
      _hideLoading();
    } catch (e) {
      _hideLoading();
      print('Apple登录异常: $e');
      _showErrorToast('Apple登录异常，请稍后重试');
    }
  }

  /// 显示加载状态
  void _showLoading(String message) {
    // 这里可以实现一个加载提示，例如使用CircularProgressIndicator
    Fluttertoast.showToast(
      msg: message,
      toastLength: Toast.LENGTH_SHORT,
      gravity: ToastGravity.CENTER,
      backgroundColor: Colors.black87,
      textColor: Colors.white,
    );
  }

  /// 隐藏加载状态
  void _hideLoading() {
    Fluttertoast.cancel();
  }

  /// 显示错误提示
  void _showErrorToast(String message) {
    Fluttertoast.showToast(
      msg: message,
      toastLength: Toast.LENGTH_SHORT,
      gravity: ToastGravity.CENTER,
      backgroundColor: Colors.black87,
      textColor: Colors.white,
    );
  }

  /// 显示成功提示
  void _showSuccessToast(String message) {
    Fluttertoast.showToast(
      msg: message,
      toastLength: Toast.LENGTH_SHORT,
      gravity: ToastGravity.CENTER,
      backgroundColor: Colors.black87,
      textColor: Colors.white,
    );
  }

  /// 显示协议提醒弹窗
  void _showProtocolAlert() {
    showDialog(
      context: context,
      builder: (_) => LoginProtocolAlert(
        onAgree: () {
          setState(() => agree = true);
        },
        onUserProtocol: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) => WebViewPage(
                  url: 'https://h5app.chanxuan.com/h5/kj/privacy',
                  title: '用户协议'),
            ),
          );
        },
        onPrivacyPolicy: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) => WebViewPage(
                  url: 'https://h5app.chanxuan.com/h5/kj/user', title: '隐私政策'),
            ),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
