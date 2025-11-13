import '../../config/app_env.dart';

class LogUtil {
  static d(Object? data) {
    if (AppEnv.environment != Environment.release) {
      print(data);
    }
  }
}
