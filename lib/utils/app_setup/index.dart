// 初始化第三方插件
import '../../config/app_env.dart';
import '../tool/sp_util.dart';
import 'ana_page_loop_init.dart';
import '../../pages/login/service/aliyun_login_service.dart'; // 添加阿里云登录服务导入
import '../../pages/login/service/login_manager.dart'; // 添加登录管理器导入
import '../third_party_init.dart'; // 第三方SDK初始化
import '../../provider/user_provider.dart'; // 添加用户Provider导入

/// 应用初始化方法
/// 负责初始化环境配置、第三方插件等
Future<void> appSetupInit() async {
  try {
    // 初始化环境配置（新版本）
    await AppEnv.init();

    // 初始化页面循环分析
    anaPageLoopInit();

    // 初始化本地缓存
    SpUtil.getInstance();

    // 初始化第三方SDK（微信、Apple等）
    try {
      await ThirdPartyInit.initialize();
      print('AppSetup: 第三方SDK初始化完成');
    } catch (e) {
      print('AppSetup: 第三方SDK初始化异常: $e');
    }

    // 只设置阿里云一键登录SDK回调，不立即初始化
    try {
      // 定义回调函数
      Future<void> loginSuccessHandler(String token, String? operator) async {
        await LoginManager.handleAliyunLoginCallback(token, operator);
      }

      // 设置回调
      AliyunLoginService().setOnLoginSuccessListener(loginSuccessHandler);

      // 设置切换登录方式回调
      AliyunLoginService().setOnSwitchLoginListener(() {
        // 切换到普通登录页面
        LoginManager.handleSwitchLogin();
      });

      // 设置取消登录回调
      AliyunLoginService().setOnCancelListener(() {
        // 处理取消登录
      });

      print('AppSetup: 阿里云一键登录SDK回调设置完成');
      // 注意：SDK将在用户首次需要登录时才初始化
    } catch (e) {
      print('AppSetup: 阿里云一键登录SDK回调设置异常: $e');
    }

    // 注意：UserProvider 现在会在 MultiProvider 创建时自动初始化
    // 不再需要在这里手动创建和初始化 UserProvider 实例
    print('AppSetup: UserProvider 将在应用启动后自动初始化');

    print('AppSetup: 应用初始化完成');
  } catch (e) {
    print('AppSetup: 初始化失败 $e');
  }
}
