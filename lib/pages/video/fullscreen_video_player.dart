import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fijkplayer/fijkplayer.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'dart:io';
import 'dart:async';
import '../../components/gradient_video_progress_bar.dart';

/// 全屏视频播放页面
/// 支持播放网络视频和本地视频文件
/// 包含播放控制、进度条、全屏控制等功能
class FullscreenVideoPlayer extends StatefulWidget {
  /// 视频URL，支持网络URL和本地文件路径
  final String videoUrl;
  
  /// 视频标题，可选
  final String? title;

  const FullscreenVideoPlayer({
    Key? key,
    required this.videoUrl,
    this.title,
  }) : super(key: key);

  @override
  State<FullscreenVideoPlayer> createState() => _FullscreenVideoPlayerState();
}

class _FullscreenVideoPlayerState extends State<FullscreenVideoPlayer> {
  FijkPlayer? _controller;
  bool _isPlaying = false;
  bool _showControls = true;
  bool _isInitialized = false;
  bool _hasError = false;
  String? _errorMessage;
  Duration _currentPosition = Duration.zero;
  Duration _totalDuration = Duration.zero;
  Duration _buffered = Duration.zero;
  Timer? _progressTimer;

  @override
  void initState() {
    super.initState();
    print('全屏播放器初始化，视频URL: ${widget.videoUrl}');
    _initializeVideo();
    
    // 设置全屏模式，但保持竖屏
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersive);
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
  }

  @override
  void dispose() {
    // 恢复系统UI和方向
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    
    _progressTimer?.cancel();
    _controller?.release();
    super.dispose();
  }

  /// 初始化视频播放器
  Future<void> _initializeVideo() async {
    try {
      print('开始初始化视频播放器...');
      
      _controller = FijkPlayer();
      
      // 设置数据源并自动播放
      await _controller!.setDataSource(widget.videoUrl, autoPlay: true);

      // 监听播放状态变化
      _controller!.addListener(() {
        if (mounted) {
          setState(() {
            _isPlaying = _controller!.state == FijkState.started;
            _currentPosition = _controller!.currentPos;
            _totalDuration = _controller!.value.duration;
            _isInitialized = _controller!.state != FijkState.idle;
          });
        }
      });

      setState(() {
        _isInitialized = true;
        _hasError = false;
        _errorMessage = null;
        _isPlaying = true;
      });

      // 启动定时器，每100毫秒更新一次进度
      _progressTimer = Timer.periodic(const Duration(milliseconds: 100), (timer) {
        if (_controller != null && mounted) {
          setState(() {
            _currentPosition = _controller!.currentPos;
            _buffered = _controller!.bufferPos;
          });
        }
      });

      print('视频播放器初始化成功，总时长: ${_totalDuration.inSeconds}秒');

    } catch (e) {
      print('视频播放器初始化失败: $e');
      setState(() {
        _hasError = true;
        _errorMessage = '视频加载失败: $e';
      });
    }
  }

  /// 切换播放/暂停状态
  void _togglePlayPause() {
    if (_controller != null && _isInitialized) {
      if (_isPlaying) {
        _controller!.pause();
      } else {
        _controller!.start();
      }
    }
  }

  /// 切换控制栏显示状态
  void _toggleControls() {
    setState(() {
      _showControls = !_showControls;
    });
  }

  /// 跳转到指定时间
  void _seekTo(Duration position) {
    if (_controller != null && _isInitialized) {
      _controller!.seekTo(position.inMilliseconds);
    }
  }

  /// 构建错误显示组件
  Widget _buildErrorWidget() {
    return Container(
      color: Colors.black,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline,
              color: Colors.white,
              size: 64.sp,
            ),
            SizedBox(height: 16.h),
            Text(
              '视频加载失败',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18.sp,
                fontWeight: FontWeight.w500,
              ),
            ),
            SizedBox(height: 8.h),
            Text(
              _errorMessage ?? '未知错误',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 14.sp,
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 24.h),
            ElevatedButton(
              onPressed: () {
                setState(() {
                  _hasError = false;
                  _errorMessage = null;
                });
                _initializeVideo();
              },
              child: Text('重试'),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建加载显示组件
  Widget _buildLoadingWidget() {
    return Container(
      color: Colors.black,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
            ),
            SizedBox(height: 16.h),
            Text(
              '视频加载中...',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16.sp,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建播放控制组件
  Widget _buildPlayControl() {
    return Center(
      child: Container(
        width: 80.w,
        height: 80.w,
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.5),
          shape: BoxShape.circle,
        ),
        child: IconButton(
          onPressed: _togglePlayPause,
          icon: Icon(
            _isPlaying ? Icons.pause : Icons.play_arrow,
            color: Colors.white,
            size: 40.sp,
          ),
        ),
      ),
    );
  }

  /// 构建顶部控制栏
  Widget _buildTopControls() {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: EdgeInsets.only(
          top: MediaQuery.of(context).padding.top + 16.h,
          left: 16.w,
          right: 16.w,
          bottom: 16.h,
        ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.black.withOpacity(0.7),
              Colors.transparent,
            ],
          ),
        ),
        child: Row(
          children: [
            IconButton(
              onPressed: () => Navigator.pop(context),
              icon: Icon(
                Icons.arrow_back_ios,
                color: Colors.white,
                size: 24.sp,
              ),
            ),
            SizedBox(width: 16.w),
            Expanded(
              child: Text(
                widget.title ?? '视频播放',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18.sp,
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建底部控制栏
  Widget _buildBottomControls() {
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: EdgeInsets.only(
          left: 16.w,
          right: 16.w,
          bottom: MediaQuery.of(context).padding.bottom + 16.h,
          top: 16.h,
        ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.transparent,
              Colors.black.withOpacity(0.7),
            ],
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 进度条
            if (_isInitialized)
              GradientVideoProgressBar(
                position: _currentPosition,
                duration: _totalDuration,
                buffered: _buffered,
                onSeek: _seekTo,
                barHeight: 4.h,
              ),
            SizedBox(height: 16.h),
            // 播放控制按钮
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  onPressed: () {
                    if (_controller != null && _isInitialized) {
                      final newPosition = _currentPosition - const Duration(seconds: 10);
                      _seekTo(newPosition.isNegative ? Duration.zero : newPosition);
                    }
                  },
                  icon: Icon(
                    Icons.replay_10,
                    color: Colors.white,
                    size: 28.sp,
                  ),
                ),
                SizedBox(width: 32.w),
                _buildPlayControl(),
                SizedBox(width: 32.w),
                IconButton(
                  onPressed: () {
                    if (_controller != null && _isInitialized) {
                      final newPosition = _currentPosition + const Duration(seconds: 10);
                      if (newPosition <= _totalDuration) {
                        _seekTo(newPosition);
                      }
                    }
                  },
                  icon: Icon(
                    Icons.forward_10,
                    color: Colors.white,
                    size: 28.sp,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTap: _toggleControls,
        child: Stack(
          children: [
            // 视频播放器
            _hasError
                ? _buildErrorWidget()
                : _isInitialized
                    ? Container(
                        width: double.infinity,
                        height: double.infinity,
                        child: FijkView(
                          player: _controller!,
                          fit: FijkFit.cover,
                          panelBuilder: (FijkPlayer player, FijkData data, BuildContext context, Size viewSize, Rect texturePos) {
                            return Container(); // 返回空容器来隐藏所有控制器
                          },
                        ),
                      )
                    : _buildLoadingWidget(),
            
            // 播放控制按钮（居中）
            if (_showControls && _isInitialized && !_isPlaying)
              _buildPlayControl(),
            
            // 顶部控制栏
            if (_showControls) _buildTopControls(),
            
            // 底部控制栏
            if (_showControls) _buildBottomControls(),
          ],
        ),
      ),
    );
  }
} 