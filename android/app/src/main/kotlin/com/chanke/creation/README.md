# 视频特效处理框架使用指南

## 架构概览

本框架采用分层架构设计，包含以下核心组件：

### 1. 渲染层
- **GLVideoRenderer**: OpenGL ES 基础渲染器
- **EffectRenderer**: 特效渲染器（画中画、贴纸、边框、扫光）
- **FilterRenderer**: 滤镜渲染器（基于 GPUImage）

### 2. 音频处理层
- **AudioMixer**: 音频混合器，支持背景音乐混音

### 3. 编码层
- **VideoEncoder**: 视频编码器，支持 H.264/H.265
- **VideoEncodingTask**: 编码任务管理

### 4. 核心处理器
- **VideoEffectProcessor**: 整合所有组件的主处理器

## 功能特性

### 画面特效
- ✅ 画中画（Picture in Picture）
- ✅ 动态贴纸（GIF 动画）
- ✅ 边框效果
- ✅ 扫光动画
- ✅ 50+ 内置滤镜
- ✅ LUT 滤镜支持

### 音频处理
- ✅ 背景音乐混音
- ✅ 音量调节
- ✅ 淡入淡出效果

### 视频处理
- ✅ 智能抽帧
- ✅ H.264/H.265 编码
- ✅ 自动保存到相册

## 使用示例

```kotlin
// 创建处理配置
val config = VideoEffectProcessor.ProcessConfig(
    backgroundVideoPath = "/path/to/video.mp4",
    foregroundVideoPath = "/path/to/pip_video.mp4", // 可选
    outputPath = "/path/to/output.mp4",
    settings = EffectSettings(
        applyPip = true,
        applySticker = true,
        applyBorder = true,
        applySweepLight = true,
        applyFilter = true,
        applyMusic = true,
        applyFrameDrop = false
    ),
    filterType = FilterRenderer.Companion.FilterType.SEPIA,
    filterIntensity = 0.8f,
    musicPath = "https://example.com/music.mp3",
    frameDropRate = 0.01f // 1% 抽帧率
)

// 创建处理器
val processor = VideoEffectProcessor(context)

// 处理视频
lifecycleScope.launch {
    processor.processVideo(config) { progress ->
        // 更新进度
        progressBar.progress = (progress * 100).toInt()
    }
}
```

## 资源文件结构

```
assets/
├── stickers/
│   └── default/
│       ├── frame_001.png
│       ├── frame_002.png
│       └── ...
├── borders/
│   └── default.png
├── filters/
│   └── tone_curve.acv
└── luts/
    └── warm.png
```

## 性能优化建议

1. **分辨率控制**：建议输出分辨率不超过 1080p
2. **码率设置**：根据分辨率自动计算最优码率
3. **内存管理**：及时释放不使用的 Bitmap 资源
4. **并行处理**：音视频分离处理，提高效率

## 权限要求

```xml
<uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE" />
<uses-permission android:name="android.permission.WRITE_EXTERNAL_STORAGE" />
<uses-permission android:name="android.permission.INTERNET" /> <!-- 如果使用网络音乐 -->
```

## 注意事项

1. 需要 Android 7.0 (API 24) 以上
2. 建议在独立线程或协程中处理
3. 处理大视频时注意内存占用
4. 确保有足够的存储空间

## 扩展开发

### 自定义滤镜
```kotlin
// 继承 GPUImageFilter 创建自定义滤镜
class CustomFilter : GPUImageFilter() {
    // 实现自定义着色器
}
```

### 自定义特效
```kotlin
// 修改 EffectRenderer 添加新特效
// 编写对应的 GLSL 着色器
```

## 技术栈

- OpenGL ES 3.0+
- MediaCodec API
- GPUImage for Android 2.0
- Kotlin Coroutines
- Android Architecture Components 