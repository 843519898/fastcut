import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../utils/webview_handlers.dart';

class H5RoutePage extends StatefulWidget {
  final String url;
  final String title;
  final Map<String, dynamic>? params;

  const H5RoutePage({
    Key? key,
    required this.url,
    this.title = '',
    this.params,
  }) : super(key: key);

  @override
  _H5RoutePageState createState() => _H5RoutePageState();
}

class _H5RoutePageState extends State<H5RoutePage> {
  late InAppWebViewController _webController;
  late WebViewHandlers _webViewHandlers;
  final GlobalKey webViewKey = GlobalKey();

  String _addEnvParameter(String url) {
    Uri uri = Uri.parse(url);
    Map<String, String> params = Map<String, String>.from(uri.queryParameters);

    if (!params.containsKey('env')) {
      params['env'] = 'flutter';
    }

    Uri newUri = uri.replace(queryParameters: params);
    print(newUri);
    return newUri.toString();
  }

  @override
  Widget build(BuildContext context) {
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
      ),
    );

    return Scaffold(
      backgroundColor: Colors.white,
      // 只有当title不为空时才显示AppBar
      appBar: widget.title.isNotEmpty ? AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios, 
            color: Color(0xFF1C1C1E), 
            size: 22,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          widget.title,
          style: TextStyle(
            color: Color(0xFF1C1C1E),
            fontSize: 18.sp,
            fontWeight: FontWeight.w500,
          ),
        ),
        centerTitle: true,
      ) : null,
      body: SafeArea(
          top: false, // AppBar会自动处理顶部安全区域，或保持原始设计
          bottom: true,
          child: InAppWebView(
        key: webViewKey,
        initialSettings: InAppWebViewSettings(
          transparentBackground: true, // 允许透明
          supportZoom: false, // 禁用缩放
        ),
        initialUrlRequest: URLRequest(
          url: WebUri(_addEnvParameter(widget.url)),
        ),
        onWebViewCreated: (controller) async {
          _webController = controller;
          _webViewHandlers = WebViewHandlers(
            context: context,
            webController: _webController,
          );
          _webViewHandlers.setupHandlers();
        },
        onLoadStart: (controller, url) {
          // 页面开始加载
        },
        onLoadStop: (controller, url) async {
          // 页面加载完成
          await _webViewHandlers.injectBridge();
        },
      ))
    );
  }
}
