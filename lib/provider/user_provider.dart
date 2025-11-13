import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../utils/storage_util.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'dart:async';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:flutter_module/services/common_service.dart';

class UserProvider with ChangeNotifier {
  Map _userInfo = {};
  bool _isInitialized = false;

  Map get userInfo => _userInfo;
  bool get isLoggedIn {
    final hasToken = _userInfo.containsKey('token');
    final tokenNotEmpty = _userInfo['token'] != null && _userInfo['token'] != '';
    final result = hasToken && tokenNotEmpty;
    print('isLoggedIn检查 - hasToken: $hasToken, tokenNotEmpty: $tokenNotEmpty, token值: ${_userInfo['token']}, 最终结果: $result');
    return result;
  }

  // 是否打开价格销售额脱敏
  bool get isSensitivePrice {
    final hasToken = _userInfo.containsKey('token');
    final tokenNotEmpty = _userInfo['token'] != null && _userInfo['token'] != '';
    if (!hasToken || !tokenNotEmpty) {
      return true;
    } else {
      return _userInfo['is_sensitive_price'] ?? true;
    }
  }

  // 是否打开销量脱敏
  bool get isSensitiveWhitelist {
    final hasToken = _userInfo.containsKey('token');
    final tokenNotEmpty = _userInfo['token'] != null && _userInfo['token'] != '';
    if (!hasToken || !tokenNotEmpty) {
      return true;
    } else {
      return !(_userInfo['is_sensitive_whitelist'] ?? false);
    }
  }

  String? get userId => _userInfo['id'];
  bool get isInitialized => _isInitialized;

  // 构造函数中延迟初始化
  UserProvider() {
    // 使用 Future.microtask 来延迟执行异步初始化
    Future.microtask(() async {
      if (!_isInitialized) {
        await init();
      }
    });
  }

  // 从持久化存储加载用户信息
  Future<void> loadUserInfoFromStorage() async {
    print('开始从存储加载用户信息...');

    try {
      // 检查 SharedPreferences 中的所有相关数据
      final prefs = await SharedPreferences.getInstance();
      final allKeys = prefs.getKeys();
      print('SharedPreferences 中的所有键: $allKeys');

      // 检查各种可能的用户信息键
      final userInfoStr = prefs.getString('user_info');
      final userTokenStr = prefs.getString('user_token');
      final biTokenStr = prefs.getString('bi_token');
      final userInfoKeyStr = prefs.getString('userInfoKey');

      print('user_info 原始字符串: $userInfoStr');
      print('user_token 原始字符串: $userTokenStr');
      print('bi_token 原始字符串: $biTokenStr');
      print('userInfoKey 原始字符串: $userInfoKeyStr');

      // 从 StorageUtil 获取用户信息
      final data = await StorageUtil.getUserInfo();
      print('StorageUtil.getUserInfo() 返回的原始数据: $data');
      print('数据类型: ${data.runtimeType}');
      print('数据是否为空: ${data.isEmpty}');

      if (data.isNotEmpty) {
        print('转换后的 token: ${data['token']}');
        _userInfo = data;
        print('设置后的 _userInfo: $_userInfo');
        print('设置后的 isLoggedIn: $isLoggedIn');
      } else {
        print('StorageUtil 中没有用户信息，检查 SharedPreferences 中的数据...');

        if (userTokenStr != null && userTokenStr.isNotEmpty) {
          // 如果有 token，构建用户信息
          _userInfo = {
            'token': userTokenStr,
          };

          // 如果还有用户信息，尝试解析
          if (userInfoStr != null && userInfoStr.isNotEmpty) {
            try {
              final userInfoData =
                  json.decode(userInfoStr) as Map<String, dynamic>;
              _userInfo.addAll(userInfoData);
              print('从 SharedPreferences 解析的用户信息: $userInfoData');
            } catch (e) {
              print('解析 SharedPreferences 用户信息失败: $e');
            }
          }

          print('从 SharedPreferences 构建的 _userInfo: $_userInfo');
          print('构建后的 isLoggedIn: $isLoggedIn');
        } else {
          print('SharedPreferences 中也没有有效的 token');
          _userInfo = {};
        }
      }

      notifyListeners();
      print('用户信息加载完成，最终 isLoggedIn: $isLoggedIn');
    } catch (e) {
      print('加载用户信息时发生错误: $e');
      _userInfo = {};
      notifyListeners();
    }
  }

  // 更新用户信息并保存到持久化存储
  Future<void> updateUserInfo(Map userInfo) async {
    if (userInfo.containsKey('data') && userInfo['data'] != '') {
      _userInfo = userInfo['data'];
      await StorageUtil.saveUserInfo(_userInfo);
      notifyListeners();
    } else if (userInfo.containsKey('token') && userInfo['token'] != '') {
      _userInfo = userInfo;
      // 保存到持久化存储
      await StorageUtil.saveUserInfo(userInfo);
      notifyListeners();
    } else {
      clearUserInfo();
    }
  }

  // 清除用户信息并从持久化存储中删除
  Future<void> clearUserInfo() async {
    _userInfo = {};
    // 从持久化存储中删除
    await StorageUtil.clearUserInfo();
    notifyListeners();
  }

  bool _isRelease = false; // 保守默认：默认隐藏（审核安全）
  bool get isRelease => _isRelease;

  void setIsRelease(bool value) {
    _isRelease = value;
    notifyListeners();
  }
  //  隐藏功能接口
  Future<void> getAppCtrl() async {
    try {
      // 添加超时机制，避免阻塞过久
      final packageInfo = await PackageInfo.fromPlatform().timeout(
        const Duration(seconds: 5),
        onTimeout: () => throw TimeoutException('PackageInfo获取超时'),
      );

      // 网络请求添加超时和错误处理
      final res = await appCtrl({'ver': packageInfo.version}).timeout(
        const Duration(seconds: 10),
        onTimeout: () => throw TimeoutException('appCtrl网络请求超时'),
      );
      
      print('getAppCtrl结果: $res');
      
      if (res is Map && res['code'] == 0) {
        final data = res['data'];
        if (data != null && data is Map && data.containsKey(packageInfo.version)) {
          if (data[packageInfo.version] == 2) {
            setIsRelease(true);
          } else {
            setIsRelease(false);
          }
        } else {
          print('getAppCtrl: 数据格式异常，使用默认配置(隐藏)');
          setIsRelease(false); // 使用默认配置（隐藏）
        }
      } else {
        print('getAppCtrl: 接口返回异常，使用默认配置(隐藏)');
        setIsRelease(false); // 使用默认配置（隐藏）
      }
    } catch (e) {
      print('getAppCtrl异常: $e，使用默认配置(隐藏)');
      setIsRelease(false); // 发生异常时使用默认配置（隐藏）
    }
  }

  Future<void> init() async {
    if (_isInitialized) {
      print('UserProvider已经初始化过了，跳过重复初始化');
      return;
    }

    print('UserProvider开始初始化...');
    await loadUserInfoFromStorage();
    _isInitialized = true;
    print('UserProvider初始化完成');
  }
}
