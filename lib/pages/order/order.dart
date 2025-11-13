import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import '../../utils/webview_handlers.dart';
import '../../config/app_env.dart';

class Order extends StatefulWidget {
  const Order({Key? key}) : super(key: key);

  @override
  _OrderState createState() => _OrderState();
}

class _OrderState extends State<Order>
    with AutomaticKeepAliveClientMixin, WidgetsBindingObserver {
  final String url =
      '${AppEnv.h5BaseUrl}/mini-selection/pagesB/earnings/index?isKj=1&env=flutter&isInApp=1';
  late InAppWebViewController _webController;
  late WebViewHandlers _webViewHandlers;
  final GlobalKey webViewKey = GlobalKey();
  bool _isLoading = true;
  bool _hasError = false;
  String _errorMessage = '';

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    print('收益页面URL: $url');
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_isLoading && !_hasError) {
      _webController.reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
      ),
    );

    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          InAppWebView(
            key: webViewKey,
            initialSettings: InAppWebViewSettings(
              transparentBackground: true,
              supportZoom: false,
              javaScriptEnabled: true,
              domStorageEnabled: true,
              databaseEnabled: true,
            ),
            initialUrlRequest: URLRequest(url: WebUri(url)),
            onWebViewCreated: (controller) async {
              print('收益页面WebView创建成功');
              _webController = controller;
              _webViewHandlers = WebViewHandlers(
                context: context,
                webController: _webController,
              );
              _webViewHandlers.setupHandlers();
            },
            onLoadStart: (controller, url) {
              print('收益页面开始加载: $url');
              setState(() {
                _isLoading = true;
                _hasError = false;
              });
            },
            onLoadStop: (controller, url) async {
              print('收益页面加载完成: $url');
              setState(() {
                _isLoading = false;
              });
              await _webViewHandlers.injectBridge();
            },
            onReceivedError: (controller, request, error) {
              setState(() {
                _isLoading = false;
                _hasError = true;
                _errorMessage = '加载失败: ${error.description}';
              });
            },
            onConsoleMessage: (controller, consoleMessage) {
              print('收益页面Console: ${consoleMessage.message}');
            },
          ),

          // 加载指示器
          if (_isLoading)
            Container(
              color: Colors.white,
              child: const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(
                        Color(0xFF8E8E93),
                      ),
                    ),
                    SizedBox(height: 16),
                    Text('加载中...', style: TextStyle(color: Color(0xFF8E8E93))),
                  ],
                ),
              ),
            ),

          // 错误提示
          if (_hasError)
            Container(
              color: Colors.white,
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.error, size: 64, color: Colors.red),
                    const SizedBox(height: 16),
                    Text(
                      '加载失败: $_errorMessage',
                      style: TextStyle(color: Color(0xFF8E8E93)),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () {
                        setState(() {
                          _isLoading = true;
                          _hasError = false;
                        });
                        _webController.reload();
                      },
                      child: const Text(
                        '重新加载',
                        style: TextStyle(color: Color(0xFF8E8E93)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
