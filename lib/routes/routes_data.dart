import 'package:flutter/material.dart';
import 'route_name.dart';
import '../pages/error_page/error_page.dart';
import '../pages/app_main.dart';
import '../pages/splash/splash.dart';
import '../pages/video/loading.dart';
import '../pages/video/edit_video.dart';
import '../pages/video/edit.dart';
import '../pages/login/normal_login_page.dart';
import '../pages/login/forgot_password_page.dart';
import '../pages/login/forgot_password_reset_page.dart';
import '../pages/login/forgot_password_code_page.dart';
import '../pages/home/clip_pages.dart'; // 添加剪辑页面导入
import '../pages/web_view/h5_route_page.dart';
import '../pages/tools/toolbox_page.dart';
import '../pages/video/fullscreen_video_player.dart';
import '../pages/search/search_page.dart'; // 添加搜索页面导入
import '../pages/login/bind_phone_page.dart';
import '../pages/login/bind_phone_code_page.dart';
import '../pages/login/apple_bind_phone_page.dart';
import '../pages/login/apple_bind_phone_code_page.dart';
import '../pages/mine/change_phone_page.dart';
import '../pages/mine/change_phone_code_page.dart';
import '../pages/mine/old_phone_verify_code_page.dart';
import '../pages/chandou_center/chandou_list.dart';
import '../pages/chandou_center/index.dart';
import '../pages/vip/index.dart';
import '../pages/order_record/index.dart';
import '../pages/web_view/web_view_page.dart';
import '../pages/video/removalp.dart';
import '../pages/video/removalp_loading.dart';
import '../pages/mine/setting_page.dart';
import '../pages/share_demo/share_demo_page.dart';
import '../pages/video/use_tutorials.dart';

final String initialRoute = RouteName.splashPage; // 初始默认显示的路由

final Map<String,
        StatefulWidget Function(BuildContext context, {dynamic params})>
    routesData = {
  // 页面路由定义...
  RouteName.appMain: (context, {params}) => AppMain(params: params),
  RouteName.splashPage: (context, {params}) => SplashPage(),
  RouteName.error: (context, {params}) => ErrorPage(params: params),
  RouteName.login: (context, {params}) => NormalLoginPage(params: params),
  RouteName.normalLogin: (context, {params}) => NormalLoginPage(params: params),
  RouteName.bindPhone: (context, {params}) => BindPhonePage(params: params),
  RouteName.bindPhoneCode: (context, {params}) =>
      BindPhoneCodePage(params: params),
  RouteName.appleBindPhone: (context, {params}) =>
      AppleBindPhonePage(params: params),
  RouteName.appleBindPhoneCode: (context, {params}) =>
      AppleBindPhoneCodePage(params: params),
  RouteName.loading: (context, {params}) => Loading(params: params),
  RouteName.editVideo: (context, {params}) => EditVideoPage(params: params),
  RouteName.edit: (context, {params}) => Edit(params: params),
  RouteName.forgotPassword: (context, {params}) =>
      ForgotPasswordPage(params: params),
  RouteName.forgotPasswordReset: (context, {params}) =>
      ForgotPasswordResetPage(params: params),
  RouteName.forgotPasswordCode: (context, {params}) =>
      ForgotPasswordCodePage(params: params),
  RouteName.changePhone: (context, {params}) => ChangePhonePage(params: params),
  RouteName.changePhoneCode: (context, {params}) =>
      ChangePhoneCodePage(params: params),
  RouteName.oldPhoneVerifyCode: (context, {params}) =>
      OldPhoneVerifyCodePage(params: params),
  RouteName.clipPages: (context, {params}) => ClipPagesPage(params: params),
  RouteName.h5RoutePage: (context, {params}) => H5RoutePage(
        url: params['url'],
        title: params['title'] ?? '',
        params: params['params'],
      ),
  RouteName.toolboxPage: (context, {params}) =>
      const ToolboxPage(hasBack: true), // 添加工具箱页面路由
  RouteName.fullscreenVideoPlayer: (context, {params}) => FullscreenVideoPlayer(
        videoUrl: params['videoUrl'],
        title: params['title'],
      ), // 添加全屏视频播放页面路由
  RouteName.searchPage: (context, {params}) => SearchPage(
        keyword: params?['keyword'],
      ), // 添加搜索页面路由
  RouteName.chandouCenter: (context, {params}) => ChandouCenter(params: params),
  RouteName.chandouList: (context, {params}) => ChandouListPage(params: params),
  RouteName.vip: (context, {params}) => VipPage(
      fromNative: params == null
          ? '0'
          : (params is String ? params : params['fromNative'] ?? '0')),
  RouteName.orderRecord: (context, {params}) => const OrderRecordPage(),
  RouteName.webView: (context, {params}) => WebViewPage(
        url: params['url'],
        title: params['title'] ?? '网页',
      ),
  RouteName.removalp: (context, {params}) => Removalp(params: params),
  RouteName.removalpLoading: (context, {params}) => RemovalpLoading(params: params),
  RouteName.setting: (context, {params}) => SettingPage(params: params),
  RouteName.shareDemo: (context, {params}) => ShareDemoPage(),
  RouteName.useTutorials: (context, {params}) => UseTutorialsPage(params: params),
};
