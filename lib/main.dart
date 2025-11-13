import 'package:flutter/material.dart';
import 'package:flutter_module/components/layouts/basic_layout.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
// import 'package:jh_debug/jh_debug.dart' show DebugMode, jhDebug, jhDebugMain;
import 'routes/generate_route.dart' show generateRoute;
import 'routes/routes_data.dart'; // 路由配置
import 'providers_config.dart' show providersConfig; // providers配置文件
import 'provider/theme_store.p.dart'; // 全局主题
import 'config/common_config.dart' show commonConfig;
import 'package:ana_page_loop/ana_page_loop.dart' show anaAllObs;
import 'routes/routes_change.dart' show routeObserver; // 导入全局路由观察者

/// 应用主入口
/// 负责初始化Flutter应用和相关配置
void main() async {
  // 确保Flutter绑定初始化
  WidgetsFlutterBinding.ensureInitialized();

  // 启动Flutter应用
  runApp(
    MultiProvider(
      providers: providersConfig,
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<ThemeStore>(
      builder: (context, themeStore, child) {
        return BasicLayout(
          child: MaterialApp(
            navigatorKey: commonConfig.getGlobalKey,
            showPerformanceOverlay: false,
            locale: const Locale('zh', 'CH'),
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: const [
              Locale('zh', 'CH'),
              Locale('en', 'US'),
            ],
            theme: themeStore.getTheme,
            initialRoute: initialRoute,
            onGenerateRoute: generateRoute, // 路由处理
            debugShowCheckedModeBanner: false,
            navigatorObservers: [...anaAllObs(), routeObserver], // 添加全局路由观察者，确保 RouteChangeMixin 能生效
          ),
        );
      },
    );
  }
}
