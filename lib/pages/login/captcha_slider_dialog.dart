import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'dart:convert';
import 'package:flutter/foundation.dart';

/// 滑块验证码弹窗
class CaptchaSliderDialog extends StatefulWidget {
  final String url;
  final void Function(String ticket)? onVerify;
  final VoidCallback? onClose;

  const CaptchaSliderDialog({
    super.key,
    required this.url,
    this.onVerify,
    this.onClose,
  });

  @override
  State<CaptchaSliderDialog> createState() => _CaptchaSliderDialogState();
}

class _CaptchaSliderDialogState extends State<CaptchaSliderDialog> {
  late final WebViewController _controller;

  @override
  void initState() {
    super.initState();
    if (defaultTargetPlatform != TargetPlatform.android) {
      _controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        // 为iOS注册通道
        ..addJavaScriptChannel('setAction', onMessageReceived: _onJsMessage)
        ..setBackgroundColor(const Color(0x00000000))
        ..setNavigationDelegate(
          NavigationDelegate(
            onPageFinished: (url) {
              _controller.runJavaScript(
                "document.body.style.background = 'transparent'; document.documentElement.style.background = 'transparent';",
              );
            },
          ),
        )
        ..loadRequest(Uri.parse(widget.url));
    } else {
      _controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        // 为iOS注册通道
        ..addJavaScriptChannel('setAction', onMessageReceived: _onJsMessage)
        // 为安卓注册通道 - 根据H5代码中的调用方式
        ..addJavaScriptChannel('messageHandlers',
            onMessageReceived: _onJsMessage)
        // 注册WebViewJavascriptBridgeReturn通道，与H5代码中的window.WebViewJavascriptBridgeReturn对应
        ..addJavaScriptChannel('WebViewJavascriptBridge',
            onMessageReceived: _onJsMessage)
        ..setBackgroundColor(const Color(0x00000000))
        ..setNavigationDelegate(
          NavigationDelegate(
            onPageFinished: (url) {
              _controller.runJavaScript(
                "document.body.style.background = 'transparent'; document.documentElement.style.background = 'transparent';",
              );
              // 注入桥接代码，确保安卓和iOS都能正确通信
              _injectJavascriptBridge();
            },
          ),
        )
        ..loadRequest(Uri.parse(widget.url));
    }
  }

  /// 注入JavaScript桥接代码，确保安卓端能正确接收消息
  void _injectJavascriptBridge() {
    // 注入桥接代码，处理安卓和iOS的通信差异
    _controller.runJavaScript('''
      // 确保安卓端的消息能被正确处理
      if (window.messageHandlers && !window.messageHandlers.setAction) {
        window.messageHandlers.setAction = function(data) {
          WebViewJavascriptBridge.postMessage(data);
        };
      }
    ''');
  }

  void _onJsMessage(JavaScriptMessage message) {
    try {
      // 兼容字符串和对象
      Map<String, dynamic>? dataDic;
      final body = message.message;

      // 主要解析方法
      if (body.isNotEmpty) {
        try {
          // 尝试直接解析JSON
          if (body.trim().startsWith('{')) {
            dataDic = json.decode(body) as Map<String, dynamic>?;
          }
        } catch (parseError) {
          // 如果直接解析失败，尝试处理特殊字符后再解析
          try {
            // 处理可能的转义字符问题
            String processedBody =
                body.replaceAll("\\'", "'").replaceAll("\\\\", "\\");
            dataDic = json.decode(processedBody) as Map<String, dynamic>?;
          } catch (secondError) {
            print('JSON解析失败: $secondError');
          }
        }
      }

      if (dataDic == null) return;

      // 处理安卓端可能发送的不同格式数据
      var sessionid = dataDic['sessionid'];
      // 兼容安卓可能发送数字类型的sessionid
      if (sessionid is int) {
        sessionid = sessionid.toString();
      } else if (sessionid is String) {
        // 已经是字符串，不需处理
      } else {
        sessionid = null;
      }

      final cmdid = dataDic['cmdid'] as String?;

      // 处理验证码相关命令
      if (cmdid == 'sider-verify') {
        final params = dataDic['params'];
        Map<String, dynamic> paramsMap;

        // 兼容params可能是字符串的情况（安卓端可能会这样传递）
        if (params is String) {
          try {
            paramsMap = json.decode(params) as Map<String, dynamic>;
          } catch (e) {
            print('解析params字符串失败: $e');
            return;
          }
        } else if (params is Map) {
          paramsMap = Map<String, dynamic>.from(params);
        } else {
          return;
        }

        final msg = paramsMap['msg'] as String? ?? '';
        if (msg == 'verifySuccess') {
          final data = paramsMap['data'];
          Map<String, dynamic>? dataMap;

          // 兼容data可能是字符串的情况
          if (data is String) {
            try {
              dataMap = json.decode(data) as Map<String, dynamic>;
            } catch (e) {
              print('解析data字符串失败: $e');
              return;
            }
          } else if (data is Map) {
            dataMap = Map<String, dynamic>.from(data);
          } else {
            return;
          }

          final ticket = dataMap['ticket'] as String?;
          if (ticket != null && widget.onVerify != null) {
            widget.onVerify!(ticket);
          }
        } else if (msg == 'close') {
          if (widget.onClose != null) widget.onClose!();
          Navigator.of(context).pop();
        }
      }
    } catch (e) {
      // 记录详细错误信息，便于调试
      print('处理JS消息时出错: $e');
      print('消息内容: ${message.message}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenW = MediaQuery.of(context).size.width;
    return GestureDetector(
      onTap: () {
        if (widget.onClose != null) widget.onClose!();
        Navigator.of(context).pop();
      },
      child: Material(
        color: Colors.black.withOpacity(0.1),
        child: Center(
          child: Container(
            width: screenW - 40,
            height: screenW - 40,
            margin: EdgeInsets.only(top: 0),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: WebViewWidget(controller: _controller),
            ),
          ),
        ),
      ),
    );
  }
}
