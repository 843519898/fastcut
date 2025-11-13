import 'package:flutter/material.dart';
import 'package:flutter_module/utils/url_launcher_util.dart';
import 'dart:convert';
import 'dart:io';
import '../routes/route_name.dart';
import './native_bridge.dart';
import './storage_util.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_module/utils/download_util.dart';
import 'package:flutter/services.dart';
import 'package:flutter_module/pages/vip/buy_vip_sheet.dart';
import 'package:flutter_module/components/full_screen_loading.dart';
import 'package:flutter_module/utils/tool/cx_tools.dart';
import 'package:fluwx/fluwx.dart' as fluwx;
import 'package:provider/provider.dart';
import '../../provider/user_provider.dart';
import 'package:flutter_module/components/share/share_manager.dart';
import 'package:flutter_module/utils/tool/file_picker_util.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:path_provider/path_provider.dart';
import 'package:dio/dio.dart';
import '../../config/app_env.dart';
import '../../components/share/index.dart'; // 添加分享组件导入

class WebViewHandlers {
  final BuildContext context;
  final InAppWebViewController webController;

  WebViewHandlers({required this.context, required this.webController});

  final fluwx.Fluwx _fluwx = fluwx.Fluwx();


  // 测试用的token，实际应该从配置或环境中获取
  // final String _userToken =
  //     'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJhcHBpZCI6IjEwMDA5IiwiZXhwIjoxNzQ5Nzk0NjU2LCJpYXQiOjE3NDcyMDI2NTYsImlkIjoxMDg4MzI5Mywia2lkIjoiVVNFUi1DTU0tMTA4ODMyOTMifQ.WveJmQJBRtVkmMG1Kq0nWTHX_AlsB8ERoKdwtPt2d-0';

  void setupHandlers() {
    _setDownVideo();
    _setupGetUserToken();
    _setupRouteLinkFlutter();
    _setupRouteLink();
    _setupNaviBack();
    _setCopyContentFlutter();
    _openKjVipBuyPopupFlutter();
    _openKjBeanBuyPopupFlutter();
    _setupOpenOutlink();
    _setSaveImageLocalFlutter();
    _onShareLinkFlutter();
  }

  void _openKjVipBuyPopupFlutter() {
    webController.addJavaScriptHandler(
      handlerName: 'openKjVipBuyPopupFlutter',
      callback: (args) async {
        await BuyVipSheet.show(
          context,
          onClose: () {
            print('关闭会员弹窗');
          },
          onOk: () {
            print('打开会员弹窗成功');
          },
        );
        return jsonEncode({'err_code': 0, 'data': '打开会员弹窗成功'});
      },
    );
  }

  void _openKjBeanBuyPopupFlutter() {
    webController.addJavaScriptHandler(
      handlerName: 'openKjBeanBuyPopupFlutter',
      callback: (args) async {
        // BuyChandouSheet.show(context, onClose: () {}, onOk: () {});
        return jsonEncode({'err_code': 0, 'data': '打开购买蝉豆弹窗成功'});
      },
    );
  }

  void _setDownVideo() {
    webController.addJavaScriptHandler(
      handlerName: 'downloadFile',
      callback: (args) async {
        print('下载文件: ${args[0]}');
        String url = args[0]['url'];
        String filename = args[0]['filename'];
        try {
          await DownloadUtil.downloadFile(
            url,
            fileName: filename,
            onProgress: (progress) {
              print('下载进度: $progress');
            },
            onSuccess: () {
              print('下载成功');
            },
            onError: (error) {
              print('下载失败: $error');
              throw error;
            },
          );
          return {'url': url, 'filename': filename, 'success': true};
        } catch (error) {
          return {
            'url': url,
            'filename': filename,
            'success': false,
            'message': error.toString(),
          };
        }
      },
    );
  }

  void _setupGetUserToken() {
    webController.addJavaScriptHandler(
      handlerName: 'getUserToken',
      callback: (args) async {
        final Map userInfo = await StorageUtil.getUserInfo();
        final token = userInfo['token'] ?? '';
        return jsonEncode({
          'err_code': 0,
          'data': {'token': token},
        });
      },
    );
  }

  void _setupRouteLinkFlutter() {
    webController.addJavaScriptHandler(
      handlerName: 'routeLinkFlutter',
      callback: (args) async {
        print('routeLinkFlutter接收到的参数: $args');

        // 如果第一个参数是字符串URL
        if (args[0] is String) {
          String url = args[0];
          print('h5传过来的url: $url');

          if (url == '/Materials') {
            Navigator.of(context).pushNamedAndRemoveUntil(
              '/appMain',
              (route) => false,
              arguments: {'pageId': 1}, // 1 代表第二个tab，即素材页面
            );
          } else if (url.startsWith('kjFlutter')) {
            // 解析kjFlutter://loading?param1=value1&param2=value2格式的URL
            Uri uri = Uri.parse(url);

            // 获取路径部分（去除kjFlutter://前缀）
            String path = '/${uri.host}${uri.path}';
            print('h5传过来的path: $path');

            // 获取查询参数
            Map<String, dynamic> urlParams = {};
            uri.queryParameters.forEach((key, value) {
              urlParams[key] = value;
            });

            // 合并URL参数和传递的参数（如果有的话）
            Map<String, dynamic> finalArguments = {};
            if (args.length > 1 && args[1] is Map) {
              finalArguments.addAll(Map<String, dynamic>.from(args[1]));
            }
            finalArguments.addAll(urlParams);

            print('path: $path');
            print('finalArguments: $finalArguments');

            print(finalArguments['product']);

            // 如果是跳转到loading页面
            if (path == '/editvideo' &&
                finalArguments.containsKey('video_url')) {
              try {
                // 显示全局loading
                FullScreenLoading.show(context, text: '正在下载视频...');

                // 下载视频到本地
                String videoUrl = finalArguments['video_url'];
                String filename =
                    'digital_model_${finalArguments['task_id']}_${finalArguments['digital_model_id']}.mp4';

                String localVideoPath =
                    await downloadToLocal(videoUrl, filename);

                // 更新参数中的videoUrl为本地路径
                finalArguments['videoUrl'] = localVideoPath;
                finalArguments.remove('video_url'); // 移除原始的video_url参数

                // 关闭loading
                FullScreenLoading.hide(context);

                // 跳转到editVideo页面
                Navigator.pushNamed(
                  context,
                  RouteName.editVideo,
                  arguments: finalArguments,
                );
              } catch (e) {
                print('下载视频失败: $e');
                // 关闭loading
                FullScreenLoading.hide(context);
                // 可以选择显示错误提示或使用原始URL
                Navigator.pushNamed(
                  context,
                  path,
                  arguments: finalArguments,
                );
              }
            } else {
              // 其他情况直接跳转
              Navigator.pushNamed(
                context,
                path,
                arguments: finalArguments,
              );
            }
          } else if (url.startsWith('kjapp://wxmini')) {
            Uri uri = Uri.parse(url);
            String path = uri.queryParameters['path'] ?? '';
            _launchWeChatMiniProgram(path);
          } else {
            Navigator.pushNamed(
              context,
              RouteName.h5RoutePage,
              arguments: {'url': url},
            );
          }
        }
        // 如果第一个参数是Map对象（包含完整的参数信息）
        else if (args[0] is Map) {
          Map<String, dynamic> params = Map<String, dynamic>.from(args[0]);
          print('接收到参数对象: $params');

          // 根据参数中的type或其他标识来确定跳转的页面
          String? type = params['type'];

          if (type == 'createPeopleSale') {
            // 跳转到loading页面，传递完整的参数
            Navigator.pushNamed(
              context,
              RouteName.loading,
              arguments: params,
            );
          } else {
            // 其他类型的处理
            print('未知的参数类型: $type');
          }
        }

        return jsonEncode({'err_code': 0, 'data': '跳转成功'});
      },
    );
  }

  void _setupRouteLink() {
    webController.addJavaScriptHandler(
      handlerName: 'routeLink',
      callback: (args) async {
        print(args[0]);
        NativeBridge.navigateToNativePage(args[0]);
        return jsonEncode({'err_code': 0, 'data': '跳转成功'});
      },
    );
  }

  void _setupOpenOutlink() {
    webController.addJavaScriptHandler(
      handlerName: 'openOutlink',
      callback: (args) async {
        print('openOutlink: ${args[0]}');
        await UrlLauncherUtil.openOutlink(args[0], '抖音视频', context);
      },
    );
  }

  void _setupNaviBack() {
    webController.addJavaScriptHandler(
      handlerName: 'naviBack',
      callback: (args) {
        Navigator.pop(context);
        return jsonEncode({'err_code': 0, 'data': '跳转成功'});
      },
    );
  }

  void _setCopyContentFlutter() {
    webController.addJavaScriptHandler(
      handlerName: 'setCopyContentFlutter',
      callback: (args) async {
        await Clipboard.setData(ClipboardData(text: args[0]));
        return jsonEncode({'err_code': 0, 'data': '复制成功'});
      },
    );
  }

  void _onShareLinkFlutter() {
    webController.addJavaScriptHandler(
      handlerName: 'onShareLink',
      callback: (args) async {
        final url = args[0];
        // 创建分享数据
        final shareData = ShareData(
          title: '快剪 - 剪辑快人一步',
          description: '专业的视频剪辑工具，让你的创作更精彩！',
          url: url,
          imageUrl: '${AppEnv.h5BaseUrl}/assets/app-icon.png',
        );

        // 显示分享弹窗
        SharePopupView.show(
          context: context,
          shareData: shareData,
        );
        return jsonEncode({'err_code': 0, 'data': '分享成功'});
      },
    );
  }

  void _setSaveImageLocalFlutter() {
    webController.addJavaScriptHandler(
      handlerName: 'saveImageLocal',
      callback: (args) async {
        final urlOrBase64 = args[0];
        String? filePath;
        
        try {
          // 检查是否是base64编码的数据
          if (urlOrBase64.startsWith('data:')) {
            // 处理data URI格式的base64数据
            print('接收到data URI格式的base64编码数据，正在处理...');
            
            // 提取base64数据部分和MIME类型
            final dataUri = Uri.parse(urlOrBase64);
            final isBase64 = dataUri.scheme == 'data';
            
            if (isBase64) {
              // 数据URI格式: data:image/jpeg;base64,/9j/4AAQSkZ...
              final uriParts = urlOrBase64.split(',');
              if (uriParts.length > 1) {
                final metadata = uriParts[0];
                final base64Data = uriParts[1];
                
                // 获取MIME类型和文件扩展名
                String fileExtension = 'jpg'; // 默认扩展名
                if (metadata.contains('image/jpeg')) fileExtension = 'jpg';
                else if (metadata.contains('image/png')) fileExtension = 'png';
                else if (metadata.contains('image/gif')) fileExtension = 'gif';
                else if (metadata.contains('video/mp4')) fileExtension = 'mp4';
                
                // 解码base64数据
                final bytes = base64Decode(base64Data);
                
                // 保存到临时文件
                final tempDir = await getTemporaryDirectory();
                final tempFile = File('${tempDir.path}/temp_file_${DateTime.now().millisecondsSinceEpoch}.$fileExtension');
                await tempFile.writeAsBytes(bytes);
                
                filePath = tempFile.path;
                print('Base64数据已保存到临时文件: $filePath');
              }
            }
          } else if (urlOrBase64.startsWith('iVBOR') || 
                     urlOrBase64.startsWith('/9j/') || 
                     RegExp(r'^[A-Za-z0-9+/]+={0,2}$').hasMatch(urlOrBase64)) {
            // 处理纯base64字符串（不带data URI前缀）
            print('接收到纯base64字符串，正在处理...');
            
            String fileExtension = 'jpg';  // 默认扩展名
            
            // 尝试从base64前缀判断文件类型
            if (urlOrBase64.startsWith('iVBOR')) {
              // PNG图片
              fileExtension = 'png';
            } else if (urlOrBase64.startsWith('/9j/')) {
              // JPEG图片
              fileExtension = 'jpg';
            }
            
            try {
              // 解码base64数据
              final bytes = base64Decode(urlOrBase64);
              
              // 保存到临时文件
              final tempDir = await getTemporaryDirectory();
              final tempFile = File('${tempDir.path}/temp_file_${DateTime.now().millisecondsSinceEpoch}.$fileExtension');
              await tempFile.writeAsBytes(bytes);
              
              filePath = tempFile.path;
              print('纯Base64数据已保存到临时文件: $filePath');
            } catch (e) {
              print('解码base64数据失败: $e');
              
              // 尝试补全base64字符串（有时base64可能被截断）
              int remainder = urlOrBase64.length % 4;
              if (remainder > 0) {
                String paddedBase64 = urlOrBase64;
                // 添加足够的'='来补齐4的倍数长度
                paddedBase64 += '=' * (4 - remainder);
                try {
                  final bytes = base64Decode(paddedBase64);
                  final tempDir = await getTemporaryDirectory();
                  final tempFile = File('${tempDir.path}/temp_file_${DateTime.now().millisecondsSinceEpoch}.$fileExtension');
                  await tempFile.writeAsBytes(bytes);
                  filePath = tempFile.path;
                  print('补全后的Base64数据已保存到临时文件: $filePath');
                } catch (e) {
                  print('补全后的base64解码仍然失败: $e');
                  throw Exception('无效的base64数据');
                }
              } else {
                throw Exception('无效的base64数据');
              }
            }
          } else if (urlOrBase64.startsWith('http://') || urlOrBase64.startsWith('https://')) {
            // 处理HTTP链接
            print('接收到HTTP链接，正在下载...');

            filePath = await downloadToLocal(urlOrBase64, 'code_kefu_ckj_inviations.png');
            
            print('文件已下载到: $filePath');
          } else {
            // 可能是本地文件路径
            filePath = urlOrBase64;
            print('使用提供的本地文件路径: $filePath');
          }
          
          // 保存到相册
          if (filePath != null) {
            final savedVideoIdentifier = await FilePickerUtil.saveVideoToLocal(filePath);
            if (savedVideoIdentifier != null) {
              // Fluttertoast.showToast(
              //   msg: "保存成功",
              //   toastLength: Toast.LENGTH_LONG,
              //   gravity: ToastGravity.CENTER,
              // );
              print('文件已保存到相册，标识符: $savedVideoIdentifier');
            } else {
              Fluttertoast.showToast(
                msg: "保存失败",
                toastLength: Toast.LENGTH_LONG, 
                gravity: ToastGravity.CENTER,
              );
              print('保存到相册失败');
            }
          } else {
            Fluttertoast.showToast(
              msg: "处理文件失败",
              toastLength: Toast.LENGTH_LONG,
              gravity: ToastGravity.CENTER,
            );
            print('处理文件失败: 无法获取有效的文件路径');
          }
        } catch (e) {
          print('保存文件时出错: $e');
          Fluttertoast.showToast(
            msg: "保存失败: ${e.toString()}",
            toastLength: Toast.LENGTH_LONG,
            gravity: ToastGravity.CENTER,
          );
        }
        return jsonEncode({'err_code': 0, 'data': '保存成功'});
      },
    );
  }

  // 注入JS桥接代码
  Future<void> injectBridge() async {
    await webController.evaluateJavascript(
      source: """
      // 暴露全局方法供Flutter调用
      window.flutterCall = function(data) {
        console.log('收到Flutter数据:', data);
        return Promise.resolve('JS已处理');
      };
      
      // 初始化messageHandlers
      window.messageHandlers = {
        setData: function(data) {
          window.flutter_inappwebview.callHandler('handleData', data);
        }
      };
    """,
    );
  }

  Future<void> _callJSFunction() async {
    // 调用JS并获取返回值
    final response = await webController.evaluateJavascript(
      source: 'flutterCall({action: "refresh"})',
    );
    print('JS响应: $response');
  }

  Future<void> _launchWeChatMiniProgram(path) async {
    try {
      print('🚀 准备跳转微信小程序: gh_31dc613661b0');
      print('📄 目标页面: $path');

      // 检查微信是否已安装
      bool wechatInstalled = await ShareManager.checkWeChatInstalled();
      if (!wechatInstalled) {
        print('❌ 微信未安装，无法跳转小程序');
        return;
      }

      // 获取用户token
      String? token;
      final userProvider = Provider.of<UserProvider>(context, listen: false);
      if (userProvider.isLoggedIn && userProvider.userInfo['token'] != null) {
        token = userProvider.userInfo['token'];
        print('🔑 获取到用户token: $token');
      } else {
        print('⚠️ 用户未登录或token为空，将不带token跳转');
      }

      // 构建带token的完整路径
      String fullPath = path;
      if (token != null && token.isNotEmpty) {
        // 检查路径是否已经包含参数
        String separator = path.contains('?') ? '&' : '?';
        fullPath = '${path}${separator}cx_token=${Uri.encodeComponent(token)}';
      }

      // 跳转到微信小程序 - 使用正确的fluwx API
      print('🚀 开始跳转微信小程序');
      print('🎯 目标小程序: gh_31dc613661b0');
      print('📄 完整页面路径: $fullPath');

      try {
        // 按照官方demo: fluwx.open(target: MiniProgram(username: 'gh_xxx'))
        print('🚀 正在发送小程序跳转请求...');

        await _fluwx.open(
          target: fluwx.MiniProgram(
            username: 'gh_31dc613661b0',
            path: fullPath,
            // miniProgramType: WXMiniProgramType.preview,
          ),
        );

        print('📤 小程序跳转请求已发送，等待响应...');
      } catch (e) {
        print('❌ 调用API异常: $e');
      }
    } catch (e) {
      print('❌ 跳转微信小程序异常: $e');
    }
  }
}
