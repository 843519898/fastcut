import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../../components/kj_colors/kj_colors.dart';
import 'package:flutter/foundation.dart';
import 'dart:convert';
import '../../utils/tool/token_manager.dart';
import '../../pages/login/service/login_manager.dart';

/// 通用WebView页面，用于显示网页内容
class WebViewPage extends StatefulWidget {
  final String url;
  final String title;

  const WebViewPage({Key? key, required this.url, this.title = '网页'})
      : super(key: key);

  @override
  _WebViewPageState createState() => _WebViewPageState();
}

class _WebViewPageState extends State<WebViewPage> {
  late final WebViewController _controller;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    final url = Uri.parse(widget.url);
    print('加载WebView: ${url.toString()}');

    if (defaultTargetPlatform != TargetPlatform.android) {
      _controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..addJavaScriptChannel(
          'setAction',
          onMessageReceived: (JavaScriptMessage message) async {
            await handleJsBridge(message.message);
          },
        )
        ..setNavigationDelegate(
          NavigationDelegate(
            onPageStarted: (String url) {
              setState(() {
                isLoading = true;
              });
            },
            onPageFinished: (String url) {
              setState(() {
                isLoading = false;
              });
              print('页面加载完成');
            },
            onWebResourceError: (WebResourceError error) {
              print('WebView错误: ${error.description}');
            },
          ),
        )
        ..loadRequest(url);
    } else {
      _controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        // 为安卓注册通道 - 根据H5代码中的调用方式
        ..addJavaScriptChannel(
          'messageHandlers',
          onMessageReceived: (JavaScriptMessage message) async {
            await handleJsBridge(message.message);
          },
        )
        // 注册WebViewJavascriptBridgeReturn通道，与H5代码中的window.WebViewJavascriptBridgeReturn对应
        ..addJavaScriptChannel(
          'WebViewJavascriptBridge',
          onMessageReceived: (JavaScriptMessage message) async {
            await handleJsBridge(message.message);
          },
        )
        ..addJavaScriptChannel(
          'setAction',
          onMessageReceived: (JavaScriptMessage message) async {
            await handleJsBridge(message.message);
          },
        )
        ..setNavigationDelegate(
          NavigationDelegate(
            onPageStarted: (String url) {
              setState(() {
                isLoading = true;
              });
            },
            onPageFinished: (String url) {
              setState(() {
                isLoading = false;
              });
              // 注入桥接代码，确保安卓和iOS都能正确通信
              _injectJavascriptBridge();
              print('页面加载完成，已注入桥接代码');
            },
            onWebResourceError: (WebResourceError error) {
              print('WebView错误: ${error.description}');
            },
          ),
        )
        ..loadRequest(url);
    }
  }

  /// 注入JavaScript桥接代码，确保安卓端能正确接收消息  仅安卓要调用
  void _injectJavascriptBridge() {
    _controller.runJavaScript('''
      // 确保安卓端的消息能被正确处理
      if (window.messageHandlers && !window.messageHandlers.setAction) {
        window.messageHandlers.setAction = function(data) {
          WebViewJavascriptBridge.postMessage(data);
        };
      }
    ''');
  }

  /// 发消息给H5
  Future<void> callH5Bridge(Map<String, dynamic> response) async {
    try {
      // 先将响应对象转为JSON字符串
      final jsonString = jsonEncode(response);

      // 对JSON字符串进行转义，处理单引号和反斜杠
      final escapedJsonString =
          jsonString.replaceAll('\\', '\\\\').replaceAll("'", "\\'");

      // 构建安全的JavaScript代码
      final js = "window.WebViewJavascriptBridgeReturn('$escapedJsonString')";

      print('准备执行JavaScript: $js');
      await _controller.runJavaScript(js);
      print('成功发送消息到H5');
    } catch (e) {
      print('发送消息到H5时出错: $e');
      // 尝试使用更安全的方式
      try {
        // 使用更安全的方式，将整个对象作为参数传递
        final jsonString = jsonEncode(response);
        await _controller.runJavaScript(
          "window.WebViewJavascriptBridgeReturn(JSON.parse('$jsonString'))",
        );
        print('使用替代方法成功发送消息到H5');
      } catch (e2) {
        print('替代方法也失败: $e2');
      }
    }
  }

  /// H5 to app - 处理来自H5的消息
  Future<void> handleJsBridge(String data) async {
    debugPrint('H5调用setAction: $data');
    Map<String, dynamic> req;
    try {
      req = jsonDecode(data);
    } catch (e) {
      debugPrint('解析H5数据失败: $e');
      return;
    }
    final String cmdid = req['cmdid'] ?? '';
    final String sessionid = req['sessionid'] ?? '';
    final params = req['params'];

    ///处理全局cmdid
    if (cmdid == 'get-user-token') {
      // 读取本地token
      final token = await TokenManager.getToken();
      if (token != null && token.isNotEmpty) {
        final response = {
          "sessionid": sessionid,
          "errCode": 0,
          "errMsg": "",
          "data": {"token": token, "appid": 10066},
        };
        await callH5Bridge(response);
      } else {
        final response = {
          "sessionid": sessionid,
          "errCode": 0,
          "errMsg": "",
          "data": {"token": "", "appid": 10066},
        };
        await callH5Bridge(response);
      }
    }
    //返回上一个页面
    else if (cmdid == 'jump-to-home') {
      Navigator.pop(context);
    }
    //登录信息
    else if (cmdid == 'user-login') {
      if (mounted) {
        // 启动登录流程，使用强制普通登录模式
        LoginManager.startLogin(forceNormalLogin: false);
      }
    }
    // 可以根据需要添加更多的命令处理
    else {
      print('未处理的cmdid: $cmdid');
    }
  }

  /// app to h5 - 发送消息给H5
  Future<void> sendJsBridge(Map<String, dynamic> data) async {
    debugPrint('app主动发送给H5: $data');
    await callH5Bridge(data);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios,
            color: Colors.black,
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          widget.title,
          style: TextStyle(
            color: Colors.black,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (isLoading)
            Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(
                  KJColors.color_primary_1,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
