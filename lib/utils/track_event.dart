import 'dart:convert';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter_module/services/common_service.dart';
import '../../../utils/storage_util.dart';
import 'dart:io';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TrackEvent {
  static const String DISTINCT_ID_KEY = 'distinct_id_key';

  static Future<void> report(String category, String action, String? opt_label, dynamic opt_value, dynamic ext) async {
    // if (AppEnv.checkEnvironment() != 'release') {
    //   return;
    // }
    String token = '';
    final Map<String, dynamic> userInfo = Map<String, dynamic>.from(await StorageUtil.getUserInfo());
    token = userInfo['token'] ?? '';
    final String strogeToken = await StorageUtil.getToken();
    reportApi({
      'action': 'baidu_event',
      'attributes': {
        'category': category,
        'action': action,
        'opt_label': opt_label ?? '',
        'opt_value': jsonEncode(opt_value),
        'ext': ext ?? ''
      },
      'client_id': '',
      'platform': Platform.isIOS ? 10066 : 10065,
      'refer': '',
      'site_id': 'cmm_jx',
      'token': token != '' ? token : strogeToken
    });
  }

  static Future<void> reportPage(String event_name, String event_type, dynamic ext) async {
    // if (AppEnv.checkEnvironment() != 'release') {
    //   return;
    // }
    final packageInfo = await PackageInfo.fromPlatform();
    final deviceModel = await getDeviceModel();
    String token = '';
    final Map<String, dynamic> userInfo = Map<String, dynamic>.from(await StorageUtil.getUserInfo());
    token = userInfo['token'] ?? '';
    final String strogeToken = await StorageUtil.getToken();

    int timestamp10 = DateTime.now().millisecondsSinceEpoch ~/ 1000;

    reportApi({
      'action': 'app_action',
      'attributes': {
        'event': {
          'event_list': [
            {
              'event_name': event_name,
              'event_time': timestamp10,
              'event_type': event_type,
              'refer': '',
              'stay_time': 0,
              'view_info': ''
            }
          ]
        },
        'ext': {},
        'info': {
          'app_info': {
            'app_package': 'com.chanke.creation',
            'app_version': packageInfo.version,
            'channel': 'chankuaijian'
          },
          'base_info': {
            'client_time': timestamp10
          },
          'device_info': {
            'ISP': '',
            'access': '',
            'device_model': deviceModel,
            'timezone': ''
          },
          'sdk_info': {
            'apk_os': Platform.isIOS ? 'iOS' : 'Android',
            'sdk_version': '1.0.0'
          },
          'system_info': {
            'os': Platform.isIOS ? 'iOS' : 'Android',
            'os_version': Platform.isIOS ? '16.0' : '31'
          }
        }
      },
      'distinct_id': await getDistinctId(),
      'client_id': await getDistinctId(),
      'platform': Platform.isIOS ? 10066 : 10065,
      'refer': '',
      'site_id': 'cmm_jx',
      'token': token != '' ? token : strogeToken
    });
  }

  static Future<String> getDeviceModel() async {
    final deviceInfo = DeviceInfoPlugin();

    if (Platform.isAndroid) {
      final androidInfo = await deviceInfo.androidInfo;
      return '${androidInfo.manufacturer} ${androidInfo.model}'; // 例如: "Xiaomi Redmi Note 8"
    } else if (Platform.isIOS) {
      final iosInfo = await deviceInfo.iosInfo;
      return iosInfo.utsname.machine; // 例如: "iPhone12,1"
    }

    return 'Unknown device';
  }

  static Future<String> getDistinctId() async {
    final prefs = await SharedPreferences.getInstance();
    String? distinctId = prefs.getString(DISTINCT_ID_KEY);
    if (distinctId != null && distinctId.isNotEmpty) {
      return distinctId;
    }

    // 如果不存在，则生成新的 distinct_id
    final deviceInfo = DeviceInfoPlugin();
    String newDistinctId = '';

    if (Platform.isAndroid) {
      final androidInfo = await deviceInfo.androidInfo;
      // 使用 Android ID 作为基础
      newDistinctId = 'ANDROID-${androidInfo.id}';
    } else if (Platform.isIOS) {
      final iosInfo = await deviceInfo.iosInfo;
      // 使用 iOS 设备的唯一标识符
      newDistinctId = 'IOS-${iosInfo.identifierForVendor}';
    }

    // 保存新生成的 distinct_id
    await prefs.setString(DISTINCT_ID_KEY, newDistinctId);
    return newDistinctId;
  }
}