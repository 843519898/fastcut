import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../services/share_service.dart';
import '../../config/app_env.dart';

class ShareDemoPage extends StatefulWidget {
  const ShareDemoPage({super.key});

  @override
  State<ShareDemoPage> createState() => _ShareDemoPageState();
}

class _ShareDemoPageState extends State<ShareDemoPage> {
  final ShareService _shareService = ShareService.instance;
  bool _wechatInstalled = false;

  @override
  void initState() {
    super.initState();
    _checkWechatStatus();
  }

  /// 检查微信安装状态
  Future<void> _checkWechatStatus() async {
    final result = await _shareService.checkWeChatAvailable();
    setState(() {
      _wechatInstalled = result['available'] ?? false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('分享功能演示'),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildStatusCard(),
            SizedBox(height: 20.h),
            _buildQuickShareSection(),
            SizedBox(height: 20.h),
            _buildContentTypeSection(),
            SizedBox(height: 20.h),
            _buildPlatformSection(),
            SizedBox(height: 20.h),
            _buildUtilitySection(),
          ],
        ),
      ),
    );
  }

  /// 状态显示卡片
  Widget _buildStatusCard() {
    return Card(
      elevation: 2,
      child: Padding(
        padding: EdgeInsets.all(16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '🔧 分享服务状态',
              style: TextStyle(
                fontSize: 16.sp,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
            SizedBox(height: 12.h),
            Row(
              children: [
                Icon(
                  Icons.chat,
                  color: _wechatInstalled ? Colors.green : Colors.red,
                  size: 20.w,
                ),
                SizedBox(width: 8.w),
                Text(
                  '微信: ${_wechatInstalled ? "已安装" : "未安装"}',
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: _wechatInstalled ? Colors.green : Colors.red,
                  ),
                ),
              ],
            ),
            SizedBox(height: 8.h),
            Row(
              children: [
                Icon(
                  Icons.share,
                  color: Colors.blue,
                  size: 20.w,
                ),
                SizedBox(width: 8.w),
                Text(
                  '系统分享: 可用',
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: Colors.blue,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// 快速分享功能区
  Widget _buildQuickShareSection() {
    return Card(
      elevation: 2,
      child: Padding(
        padding: EdgeInsets.all(16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '🚀 快速分享',
              style: TextStyle(
                fontSize: 16.sp,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
            SizedBox(height: 12.h),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _quickShareText,
                    icon: Icon(Icons.text_fields),
                    label: Text('快速分享文本'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _quickShareWebpage,
                    icon: Icon(Icons.link),
                    label: Text('快速分享网页'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// 内容类型测试区
  Widget _buildContentTypeSection() {
    return Card(
      elevation: 2,
      child: Padding(
        padding: EdgeInsets.all(16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '📄 按内容类型分享',
              style: TextStyle(
                fontSize: 16.sp,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
            SizedBox(height: 12.h),
            _buildShareButton(
              '纯文本分享',
              '分享一段纯文本内容',
              Icons.text_fields,
              Colors.green,
              () => _showShareDialog(_createTextContent()),
            ),
            SizedBox(height: 8.h),
            _buildShareButton(
              '网页链接分享',
              '分享一个网页链接',
              Icons.link,
              Colors.blue,
              () => _showShareDialog(_createWebUrlContent()),
            ),
            SizedBox(height: 8.h),
            _buildShareButton(
              '图文混合分享',
              '分享图文混合内容',
              Icons.article,
              Colors.purple,
              () => _showShareDialog(_createImageTextContent()),
            ),
          ],
        ),
      ),
    );
  }

  /// 平台测试区
  Widget _buildPlatformSection() {
    return Card(
      elevation: 2,
      child: Padding(
        padding: EdgeInsets.all(16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '🎯 按平台分享',
              style: TextStyle(
                fontSize: 16.sp,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
            SizedBox(height: 12.h),
            _buildShareButton(
              '微信好友',
              '直接分享到微信好友',
              Icons.chat,
              Color(0xFF1AAD19),
              () => _shareToSpecificPlatform(SharePlatform.wechat),
              enabled: _wechatInstalled,
            ),
            SizedBox(height: 8.h),
            _buildShareButton(
              '微信朋友圈',
              '直接分享到微信朋友圈',
              Icons.public,
              Color(0xFF1AAD19),
              () => _shareToSpecificPlatform(SharePlatform.wechatMoments),
              enabled: _wechatInstalled,
            ),
            SizedBox(height: 8.h),
            _buildShareButton(
              '系统分享',
              '使用系统原生分享',
              Icons.share,
              Colors.blueAccent,
              () => _shareToSpecificPlatform(SharePlatform.system),
            ),
          ],
        ),
      ),
    );
  }

  /// 工具功能区
  Widget _buildUtilitySection() {
    return Card(
      elevation: 2,
      child: Padding(
        padding: EdgeInsets.all(16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '🛠️ 工具功能',
              style: TextStyle(
                fontSize: 16.sp,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
            SizedBox(height: 12.h),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _copyToClipboard,
                    icon: Icon(Icons.copy),
                    label: Text('复制到剪贴板'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.grey[600],
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _checkWechatStatus,
                    icon: Icon(Icons.refresh),
                    label: Text('刷新状态'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.teal,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// 构建分享按钮
  Widget _buildShareButton(
    String title,
    String subtitle,
    IconData icon,
    Color color,
    VoidCallback onPressed, {
    bool enabled = true,
  }) {
    return Container(
      width: double.infinity,
      child: InkWell(
        onTap: enabled ? onPressed : null,
        borderRadius: BorderRadius.circular(8.r),
        child: Container(
          padding: EdgeInsets.all(12.w),
          decoration: BoxDecoration(
            border: Border.all(
              color: enabled ? color.withOpacity(0.3) : Colors.grey[300]!,
            ),
            borderRadius: BorderRadius.circular(8.r),
            color: enabled ? color.withOpacity(0.05) : Colors.grey[100],
          ),
          child: Row(
            children: [
              Icon(
                icon,
                color: enabled ? color : Colors.grey,
                size: 24.w,
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w600,
                        color: enabled ? Colors.black87 : Colors.grey,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: enabled ? Colors.grey[600] : Colors.grey,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios,
                color: enabled ? Colors.grey : Colors.grey[300],
                size: 16.w,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ============= 分享内容创建方法 =============

  ShareContent _createTextContent() {
    return ShareContent(
      type: ShareContentType.text,
      text: '这是一段测试文本，来自快剪App的分享功能演示！🎉',
    );
  }

  ShareContent _createWebUrlContent() {
    return ShareContent(
      type: ShareContentType.webUrl,
      title: '快剪 - 专业视频剪辑工具',
      description: '让视频剪辑变得简单有趣，快剪助你成为视频创作达人！',
      webUrl: '${AppEnv.h5BaseUrl}/h5/kj/download',
    );
  }

  ShareContent _createImageTextContent() {
    return ShareContent(
      type: ShareContentType.imageText,
      title: '快剪App分享',
      text: '推荐一个超好用的视频剪辑工具！',
      description: '专业视频剪辑，一键美化，快速导出',
      webUrl: '${AppEnv.h5BaseUrl}/h5/kj/download',
      imageUrl: '${AppEnv.h5BaseUrl}/assets/app-icon.png',
    );
  }

  // ============= 分享方法 =============

  /// 快速分享文本
  Future<void> _quickShareText() async {
    final success = await _shareService.quickShareText(
      '快剪App - 专业视频剪辑工具，让创作更简单！',
    );
    _showResultSnackBar(success, '文本分享');
  }

  /// 快速分享网页
  Future<void> _quickShareWebpage() async {
    final success = await _shareService.quickShareWebpage(
      '${AppEnv.h5BaseUrl}/h5/kj/download',
      title: '快剪App',
      description: '专业视频剪辑工具',
    );
    _showResultSnackBar(success, '网页分享');
  }

  /// 显示分享选择对话框
  Future<void> _showShareDialog(ShareContent content) async {
    await _shareService.showShareOptions(context, content: content);
  }

  /// 分享到指定平台
  Future<void> _shareToSpecificPlatform(SharePlatform platform) async {
    final content = _createWebUrlContent(); // 使用网页内容作为默认内容

    final success = await _shareService.share(
      content: content,
      platform: platform,
    );

    _showResultSnackBar(success, _getPlatformName(platform));
  }

  /// 复制到剪贴板
  Future<void> _copyToClipboard() async {
    final text = '快剪App - 专业视频剪辑工具\n${AppEnv.h5BaseUrl}/h5/kj/download';
    final success = await _shareService.copyToClipboard(text);
    _showResultSnackBar(success, '复制');
  }

  /// 显示结果提示
  void _showResultSnackBar(bool success, String action) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$action${success ? "成功" : "失败"}'),
        backgroundColor: success ? Colors.green : Colors.red,
        duration: Duration(seconds: 2),
      ),
    );
  }

  /// 获取平台名称
  String _getPlatformName(SharePlatform platform) {
    switch (platform) {
      case SharePlatform.wechat:
        return '微信好友';
      case SharePlatform.wechatMoments:
        return '微信朋友圈';
      case SharePlatform.wechatFavorite:
        return '微信收藏';
      case SharePlatform.system:
        return '系统分享';
    }
  }
}
