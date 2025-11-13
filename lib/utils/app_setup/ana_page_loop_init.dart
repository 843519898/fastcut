import 'package:ana_page_loop/ana_page_loop.dart' show anaPageLoop;
import '../../config/app_config.dart' show AppConfig;
import '../../routes/route_name.dart' show RouteName;
import '../tool/log_util.dart';
import 'package:flutter_module/utils/track_event.dart';

/// 初始化埋点统计插件
void anaPageLoopInit() {
  anaPageLoop.init(
    beginPageFn: (name) {
      TrackEvent.reportPage(name, 'page_enter', '');
      // TODO: 第三方埋点统计开始
      LogUtil.d('待添加：埋点统计开始$name');
    },
    endPageFn: (name) {
      TrackEvent.reportPage(name, 'page_leave', '');
      // TODO: 第三方埋点统计结束
      LogUtil.d('待添加：埋点统计结束$name');
    },
    routeRegExp: [RouteName.appMain], // 过滤路由
    debug: AppConfig.DEBUG, // 路由调试
  );
}
