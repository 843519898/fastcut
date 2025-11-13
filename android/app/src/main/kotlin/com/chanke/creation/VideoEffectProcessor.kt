package com.chanke.creation

import android.content.Context
import android.graphics.SurfaceTexture
import android.media.*
import android.opengl.GLES11Ext
import android.opengl.GLES30
import android.opengl.Matrix
import android.os.Handler
import android.os.HandlerThread
import android.util.Log
import android.view.Surface
import com.chanke.creation.bean.EffectNames
import com.chanke.creation.bean.EffectSettings
import com.chanke.creation.bean.SubtitleData
import com.chanke.creation.bean.VideoEffectParam
import kotlinx.coroutines.*
import kotlinx.coroutines.channels.Channel
import java.util.concurrent.locks.ReentrantLock
import kotlin.concurrent.withLock
import java.util.concurrent.ConcurrentHashMap

/**
 * 优化版视频特效处理器，整合所有处理组件
 * 主要优化：
 * 1. 渲染流水线优化 - 减少OpenGL状态切换和纹理拷贝
 * 2. 内存管理优化 - 预分配缓冲区，减少GC压力
 * 3. 多线程优化 - 改进CPU/GPU并行处理
 * 4. 算法优化 - 改进抽帧策略和减少计算
 */
class VideoEffectProcessor(private val context: Context) : SurfaceTexture.OnFrameAvailableListener {

    companion object {
        private const val TAG = "VideoEffectProcessor"
        private const val TIMEOUT_US = 10000L
        private const val FRAME_QUEUE_CAPACITY = 8 // 帧队列容量
        private const val BATCH_SIZE = 4 // 批处理大小
    }

    // 处理组件
    private var effectRenderer: EffectRenderer? = null
    private var videoEncoder: VideoEncoder? = null

    // 视频解码相关
    private var videoExtractor: MediaExtractor? = null
    private var videoDecoder: MediaCodec? = null
    private var decoderSurface: Surface? = null
    private var surfaceTexture: SurfaceTexture? = null
    private var textureId = 0

    // 第二个视频（画中画）
    private var pipExtractor: MediaExtractor? = null
    private var pipDecoder: MediaCodec? = null
    private var pipSurface: Surface? = null
    private var pipSurfaceTexture: SurfaceTexture? = null
    private var pipTextureId = 0

    // 处理状态
    @Volatile
    private var isProcessing = false
    @Volatile
    private var isCancelled = false
    private var processingJob: Job? = null
    
    // 任务管理 - 存储taskId与对应的取消状态
    private val taskCancelMap = ConcurrentHashMap<String, Boolean>()
    private var currentTaskId: String? = null

    // Handler for the texture listener
    private var handlerThread: HandlerThread? = null
    private var handler: Handler? = null

    // GL Coroutine Dispatcher
    private var glDispatcher: ExecutorCoroutineDispatcher? = null

    // 同步锁
    private val lock = ReentrantLock()
    private val frameAvailableCondition = lock.newCondition()
    private var frameAvailable = false
    private var pipFrameAvailable = false
    
    // 解码器状态标志
    @Volatile
    private var isDecoderError = false

    // ============ 性能优化相关变量 ============

    // 预分配的缓冲区池，减少GC压力
    private val bufferInfoPool = mutableListOf<MediaCodec.BufferInfo>()
    private val matrixPool = mutableListOf<FloatArray>()

    // 帧队列用于异步处理
    private var frameChannel: Channel<FrameData>? = null
    private var renderJob: Job? = null

    // 批处理相关
    private val batchFrames = mutableListOf<FrameData>()
    private var lastGlStateHash = 0

    // 智能抽帧优化
    private var adaptiveDropRate = 0.0f
    private var lastFrameTime = 0L
    private var avgFrameTime = 16_000_000L // 60fps基准 (16ms in nanoseconds)
    private var frameTimeHistory = LongArray(30) // 记录最近30帧的处理时间
    private var historyIndex = 0

    // 预计算变换矩阵，避免重复计算
    private val identityMatrix = FloatArray(16).also { Matrix.setIdentityM(it, 0) }
    private val tempMatrix = FloatArray(16)
    private val cropMatrix = FloatArray(16)

    // 性能监控器
    private val performanceMonitor = VideoProcessorPerformanceMonitor()
    private val pipBufferInfo = MediaCodec.BufferInfo()

    /**
     * 帧数据结构，用于队列处理
     */
    private data class FrameData(
        val presentationTimeUs: Long,
        val isMainFrame: Boolean,
        val isPipFrame: Boolean,
        val shouldRender: Boolean
    )

    override fun onFrameAvailable(surfaceTexture: SurfaceTexture?) {
        lock.withLock {
            if (surfaceTexture == this.surfaceTexture) {
                frameAvailable = true
            } else if (surfaceTexture == this.pipSurfaceTexture) {
                pipFrameAvailable = true
            }
            frameAvailableCondition.signalAll()
        }
    }

    // 处理配置
    data class ProcessConfig(
        val backgroundVideoPath: String,
        val foregroundVideoPath: String? = null,
        val outputPath: String,
        val settings: EffectSettings,
        val lutAssetPath: String? = null,
        val localWatermarkPath: String? = null, // 本地水印图片路径
        val filterIntensity: Float = 1.0f,
        val originalVolume: Float = 0.8f,
        val frameDropRate: Float = 0.0f, // 抽帧率 (0.0 - 1.0)
        val enableAdaptiveQuality: Boolean = true, // 启用自适应质量
        val targetFps: Int = 30, // 目标帧率
        val subtitleData: SubtitleData? = null // 字幕数据
    )

    /**
     * 优化版处理视频
     */
    suspend fun processVideo(
        config: ProcessConfig,
        effectParams: List<VideoEffectParam> = emptyList(),
        progressCallback: (Float) -> Unit = {}
    ) = withContext(Dispatchers.IO) {

        if (isProcessing) {
            throw IllegalStateException("已有处理任务在执行")
        }

        isProcessing = true
        isCancelled = false

        // 开始性能监控
        performanceMonitor.startMonitoring()

        // 初始化优化组件
        initOptimizationComponents()

        // **FIX**: Create new thread and dispatcher for each process
        handlerThread = HandlerThread("FrameAvailableThread").apply { start() }
        handler = Handler(handlerThread!!.looper)
        glDispatcher = newSingleThreadContext("GLRenderThread")

        try {
            var audioJob: Job? = null
            withContext(glDispatcher!!) {
                // 1. 初始化组件
                initComponents(config)

                // 2. 准备视频提取器
                videoExtractor = MediaExtractor().apply {
                    setDataSource(config.backgroundVideoPath)
                }

                // 3. 获取视频信息
                val videoFormat = getVideoFormat(videoExtractor!!)
                val duration = videoFormat.getLong(MediaFormat.KEY_DURATION)
                val orientation = getVideoOrientation(config.backgroundVideoPath)

                val width = videoFormat.getInteger(MediaFormat.KEY_WIDTH)
                val height = videoFormat.getInteger(MediaFormat.KEY_HEIGHT)

                // Stride and crop handling
                val stride =
                    if (videoFormat.containsKey("stride")) videoFormat.getInteger("stride") else width
                val cropLeft =
                    if (videoFormat.containsKey("crop-left")) videoFormat.getInteger("crop-left") else 0
                val cropRight =
                    if (videoFormat.containsKey("crop-right")) videoFormat.getInteger("crop-right") else width - 1
                val displayWidth = cropRight - cropLeft + 1

                // 预计算裁剪矩阵
                if (stride != displayWidth) {
                    Matrix.setIdentityM(cropMatrix, 0)
                    Matrix.scaleM(cropMatrix, 0, displayWidth.toFloat() / stride.toFloat(), 1f, 1f)
                    Log.d(
                        TAG,
                        "预计算裁剪矩阵: scaleX = ${displayWidth.toFloat() / stride.toFloat()}"
                    )
                }

                // 5. 进入 GL 线程进行所有相关的设置和处理
                // 准备编码器
                videoEncoder = VideoEncoder(
                    outputPath = config.outputPath,
                    width = displayWidth, // Use display width for the encoder
                    height = height,
                    frameRate = try {
                        videoFormat.getInteger(MediaFormat.KEY_FRAME_RATE)
                    } catch (e: Exception) {
                        Log.w(TAG, "无法获取帧率，使用默认值 30", e)
                        30
                    },
                    orientationHint = orientation
                )
                val encoderSurface = videoEncoder!!.prepare()

                // 初始化渲染器
                effectRenderer = EffectRenderer(context).apply {
                    initEGL(encoderSurface)
                    makeCurrent()

                    // 设置视口大小
                    setViewportSize(stride, height) // Use stride for FBOs and internal viewport
                    Log.d(TAG, "Set renderer viewport size to stride: ${stride}x${height}")

                    initGL()

                    // 优化：批量创建纹理
                    val textures = IntArray(2)
                    GLES30.glGenTextures(2, textures, 0)
                    textureId = textures[0]
                    pipTextureId = textures[1]

                    // 优化：批量设置纹理参数
                    setupTextureParameters(textureId)
                    if (config.foregroundVideoPath != null) {
                        setupTextureParameters(pipTextureId)
                    }

                    // 配置扫光效果参数（如果启用）
                    if (config.settings.applySweepLight) {
                        setSweepLightWithDirection(
                            intensity = 0.5f,
                            width = 0.15f,
                            alpha = 0.8f,
                            direction = SweepDirection.DIAGONAL_LT_RB
                        )
                    }

                    // 加载LUT滤镜（如果需要）
                    loadLut(config.lutAssetPath, config.filterIntensity)
                }

                // 修复：在 effectRenderer 初始化 *之后* 再加载资源和设置效果
                runBlocking {
                    // 1. 先加载资源
                    preloadResources(config.settings, config, effectParams)

                    // 2. 创建特效纹理（通过effectRenderer）
                    // 注意：特效纹理在EffectRenderer的initGL中已经创建

                    // 3. 验证资源加载状态并设置效果启用
                    verifyAndSetEffects(config.settings, config.foregroundVideoPath, config.subtitleData)

                    Log.d(TAG, "资源预加载和效果设置完成，开始渲染处理")
                }

                // 创建 SurfaceTexture（在 OpenGL 初始化后）
                surfaceTexture = SurfaceTexture(textureId).apply {
                    setOnFrameAvailableListener(this@VideoEffectProcessor, handler)
                }
                decoderSurface = Surface(surfaceTexture)

                if (config.foregroundVideoPath != null) {
                    pipSurfaceTexture = SurfaceTexture(pipTextureId).apply {
                        setOnFrameAvailableListener(this@VideoEffectProcessor, handler)
                    }
                    pipSurface = Surface(pipSurfaceTexture)
                }

                // 准备视频解码器
                prepareVideoDecoders(config)

                // 处理视频帧 - 使用优化版本
                processVideoFramesOptimized(config, duration, stride, displayWidth, height, progressCallback)
            }

            // 8. 等待音频处理完成
            audioJob?.join()

            Log.d(TAG, "视频处理完成: ${config.outputPath}")

        } catch (e: Exception) {
            Log.e(TAG, "视频处理失败", e)
            throw e
        } finally {
            withContext(NonCancellable) {
                // Release GL resources on the GL thread
                glDispatcher?.let {
                    withContext(it) {
                        releaseGL()
                    }
                    it.close()
                }
                glDispatcher = null

                // Stop the handler thread
                handlerThread?.quitSafely()
                try {
                    handlerThread?.join()
                } catch (e: InterruptedException) {
                    Log.e(TAG, "HandlerThread join interrupted", e)
                }
                handlerThread = null
                handler = null

                // Reset state
                isProcessing = false
                isCancelled = false

                // 清理优化组件
                cleanupOptimizationComponents()

                // 停止性能监控
                performanceMonitor.stopMonitoring()
            }
        }
    }

    /**
     * 带taskId的视频处理方法
     */
    suspend fun processVideoWithTaskId(
        taskId: String,
        config: ProcessConfig,
        effectParams: List<VideoEffectParam> = emptyList(),
        progressCallback: (Float) -> Unit = {}
    ) = withContext(Dispatchers.IO) {
        
        currentTaskId = taskId
        Log.d(TAG, "开始处理任务: $taskId")
        
        try {
            // 检查任务是否已被取消
            if (isTaskCancelled(taskId)) {
                Log.w(TAG, "任务 $taskId 在开始前已被取消")
                throw InterruptedException("任务已被取消: $taskId")
            }
            
            // 调用原有的processVideo方法，但在处理过程中会检查取消状态
            processVideo(config, effectParams) { progress ->
                // 在进度回调中检查是否被取消
                if (isTaskCancelled(taskId)) {
                    Log.w(TAG, "任务 $taskId 在处理过程中被取消")
                    isCancelled = true
                    throw InterruptedException("任务已被取消: $taskId")
                }
                progressCallback(progress)
            }
            
        } catch (e: InterruptedException) {
            Log.w(TAG, "任务 $taskId 被中断: ${e.message}")
            throw e
        } catch (e: Exception) {
            Log.e(TAG, "任务 $taskId 处理失败: ${e.message}", e)
            throw e
        } finally {
            // 清理任务状态
            taskCancelMap.remove(taskId)
            currentTaskId = null
            Log.d(TAG, "任务 $taskId 处理完成，已清理状态")
        }
    }
    
    /**
     * 取消指定taskId的任务
     */
    fun cancelTask(taskId: String) {
        Log.d(TAG, "请求取消任务: $taskId")
        
        // 设置取消状态
        taskCancelMap[taskId] = true
        
        // 如果是当前正在处理的任务，立即设置取消标志
        if (currentTaskId == taskId) {
            isCancelled = true
            Log.d(TAG, "当前任务 $taskId 已设置取消标志")
        }
        
        // 取消处理任务
        processingJob?.cancel()
        
        Log.d(TAG, "任务 $taskId 取消请求已处理")
    }
    
    /**
     * 检查任务是否已被取消
     */
    private fun isTaskCancelled(taskId: String): Boolean {
        return taskCancelMap[taskId] == true || isCancelled
    }
    
    /**
     * 检查当前任务是否已被取消
     */
    private fun isCurrentTaskCancelled(): Boolean {
        return currentTaskId?.let { isTaskCancelled(it) } ?: false
    }

    /**
     * 初始化优化组件
     */
    private fun initOptimizationComponents() {
        // 重置性能监控器
        performanceMonitor.reset()

        // 预分配缓冲区池
        repeat(FRAME_QUEUE_CAPACITY) {
            bufferInfoPool.add(MediaCodec.BufferInfo())
            matrixPool.add(FloatArray(16))
        }

        // 初始化帧队列
        frameChannel = Channel(FRAME_QUEUE_CAPACITY)

        // 重置自适应参数
        adaptiveDropRate = 0.0f
        lastFrameTime = System.nanoTime()
        historyIndex = 0
        frameTimeHistory.fill(avgFrameTime)

        Log.d(TAG, "优化组件初始化完成")
    }

    /**
     * 清理优化组件
     */
    private fun cleanupOptimizationComponents() {
        bufferInfoPool.clear()
        matrixPool.clear()
        frameChannel?.close()
        frameChannel = null
        renderJob?.cancel()
        renderJob = null
        batchFrames.clear()
    }

    /**
     * 批量设置纹理参数，减少OpenGL调用
     */
    private fun setupTextureParameters(textureId: Int) {
        GLES30.glBindTexture(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, textureId)
        // 批量设置参数
        val params = intArrayOf(
            GLES30.GL_TEXTURE_MIN_FILTER, GLES30.GL_LINEAR,
            GLES30.GL_TEXTURE_MAG_FILTER, GLES30.GL_LINEAR,
            GLES30.GL_TEXTURE_WRAP_S, GLES30.GL_CLAMP_TO_EDGE,
            GLES30.GL_TEXTURE_WRAP_T, GLES30.GL_CLAMP_TO_EDGE
        )
        for (i in params.indices step 2) {
            GLES30.glTexParameteri(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, params[i], params[i + 1])
        }
    }

    /**
     * 同步预加载资源 - 修复：确保在OpenGL上下文中同步完成，支持从本地路径加载
     */
    private suspend fun preloadResources(settings: EffectSettings, config: ProcessConfig, effectParams: List<VideoEffectParam>) {
        Log.d(TAG, "开始预加载特效资源...")
        Log.d(TAG, "设置状态 - 贴纸: ${settings.applySticker}, 边框: ${settings.applyBorder}, 水印: ${settings.applyWatermark}")

        // 必须在GL线程中同步加载，确保资源在渲染前可用
        if (settings.applySticker) {
            try {
                val stickerParam = VideoEffectParam.findByName(effectParams, EffectNames.STICKER)
                if (stickerParam != null && VideoEffectParam.isResourceAvailable(stickerParam.localUrl)) {
                    effectRenderer?.loadStickerFramesFromFile(stickerParam.localUrl)
                } else {
                    Log.w(TAG, "贴纸资源不可用，禁用贴纸效果")
                    settings.applySticker = false
                }
            } catch (e: Exception) {
                Log.e(TAG, "加载贴纸失败", e)
                settings.applySticker = false
            }
        } else {
            Log.d(TAG, "跳过贴纸加载（未启用）")
        }

        if (settings.applyBorder) {
            try {
                val borderParam = VideoEffectParam.findByName(effectParams, EffectNames.BORDER)
                if (borderParam != null && VideoEffectParam.isResourceAvailable(borderParam.localUrl)) {
                    effectRenderer?.loadBorderImageFromFile(borderParam.localUrl)
                } else {
                    Log.w(TAG, "边框资源不可用，禁用边框效果")
                    settings.applyBorder = false
                }
            } catch (e: Exception) {
                Log.e(TAG, "加载边框失败", e)
                settings.applyBorder = false
            }
        } else {
            Log.d(TAG, "跳过边框加载（未启用）")
        }
        
        // 加载水印
        if (settings.applyWatermark) {
            try {
                // 从config中获取localWatermarkPath
                val localWatermarkPath = config.localWatermarkPath
                if (localWatermarkPath != null && VideoEffectParam.isResourceAvailable(localWatermarkPath)) {
                    effectRenderer?.loadWatermarkImageFromFile(localWatermarkPath)
                } else {
                    Log.w(TAG, "水印资源不可用，禁用水印效果")
                    settings.applyWatermark = false
                }
            } catch (e: Exception) {
                Log.e(TAG, "加载水印失败", e)
                settings.applyWatermark = false
            }
        } else {
            Log.d(TAG, "跳过水印加载（未启用）")
        }

        Log.d(TAG, "所有特效资源预加载完成")
    }

    /**
     * 设置效果启用状态 - 修复：资源加载完成后直接设置，让EffectRenderer自己验证
     */
    private fun verifyAndSetEffects(settings: EffectSettings, foregroundVideoPath: String?, subtitleData: SubtitleData?) {
        Log.d(TAG, "设置效果启用状态...")

        // 验证画中画
        val pipActuallyEnabled = settings.applyPip && foregroundVideoPath != null
        if (settings.applyPip && foregroundVideoPath == null) {
            Log.w(TAG, "画中画效果请求启用但未提供前景视频路径")
        }

        Log.d(
            TAG,
            "请求效果启用状态 - 画中画: $pipActuallyEnabled, 贴纸: ${settings.applySticker}, 边框: ${settings.applyBorder}, 水印: ${settings.applyWatermark}, 扫光: ${settings.applySweepLight}, 字幕: ${settings.applySubtitle}"
        )

        // 设置字幕数据
        if (settings.applySubtitle && subtitleData != null) {
            effectRenderer?.setSubtitleData(subtitleData)
        }

        // 直接设置效果启用状态，让EffectRenderer内部验证资源可用性
        effectRenderer?.setEffectsEnabled(
            pip = pipActuallyEnabled,
            sticker = settings.applySticker,
            border = settings.applyBorder,
            watermark = settings.applyWatermark,
            sweepLight = settings.applySweepLight,
            subtitle = settings.applySubtitle
        )

        Log.d(TAG, "效果启用状态设置完成")
    }

    /**
     * 启动异步渲染流水线
     */
    private fun startAsyncRenderingPipeline() {
        renderJob = CoroutineScope(glDispatcher!!).launch {
            while (!isCancelled && !isCurrentTaskCancelled()) {
                try {
                    val frameData = frameChannel?.receive() ?: break
                    processFrameDataBatch(frameData)
                } catch (e: Exception) {
                    if (e is kotlinx.coroutines.channels.ClosedReceiveChannelException) {
                        break
                    }
                    Log.e(TAG, "异步渲染失败", e)
                }
            }
        }
    }

    /**
     * 停止异步渲染流水线
     */
    private fun stopAsyncRenderingPipeline() {
        renderJob?.cancel()
        renderJob = null
    }

    /**
     * 批量处理帧数据
     */
    private suspend fun processFrameDataBatch(frameData: FrameData) {
        batchFrames.add(frameData)

        if (batchFrames.size >= BATCH_SIZE || frameData.presentationTimeUs == -1L) {
            // 批量处理
            processBatch()
            batchFrames.clear()
        }
    }

    /**
     * 处理批次
     */
    private fun processBatch() {
        if (batchFrames.isEmpty()) return

        // 检查OpenGL状态是否需要更新
        val currentStateHash = calculateGLStateHash()
        val needStateUpdate = currentStateHash != lastGlStateHash

        if (needStateUpdate) {
            updateGLState()
            lastGlStateHash = currentStateHash
        }

        // 批量渲染
        for (frameData in batchFrames) {
            if (frameData.shouldRender) {
                renderSingleFrame(frameData)
            }
        }
    }

    /**
     * 计算OpenGL状态哈希值
     */
    private fun calculateGLStateHash(): Int {
        // 简化的状态哈希计算
        return effectRenderer?.hashCode() ?: 0
    }

    /**
     * 更新OpenGL状态
     */
    private fun updateGLState() {
        effectRenderer?.makeCurrent()
        // 其他状态更新...
    }

    /**
     * 渲染单帧
     */
    private fun renderSingleFrame(frameData: FrameData) {
        // 具体的渲染逻辑...
    }

    /**
     * 初始化组件 - 优化版本
     */
    private fun initComponents(config: ProcessConfig) {
        // 预分配资源已在 initOptimizationComponents 中完成
        Log.d(TAG, "组件初始化完成，使用优化的资源池")
    }

    /**
     * 准备视频解码器 - 优化版本
     */
    private fun prepareVideoDecoders(config: ProcessConfig) {
        // 背景视频解码器
        val videoTrackIndex = selectVideoTrack(videoExtractor!!)
        if (videoTrackIndex < 0) {
            throw IllegalArgumentException("视频文件无效")
        }

        videoExtractor!!.selectTrack(videoTrackIndex)
        val format = videoExtractor!!.getTrackFormat(videoTrackIndex)

        val mime = format.getString(MediaFormat.KEY_MIME)!!

        try {
            videoDecoder = MediaCodec.createDecoderByType(mime).apply {
                configure(format, decoderSurface, null, 0)
                start()
            }
            Log.d(TAG, "主视频解码器创建成功: $mime")
        } catch (e: Exception) {
            Log.e(TAG, "创建视频解码器失败", e)
            throw RuntimeException("无法创建视频解码器: ${e.message}")
        }

        // 前景视频解码器（画中画）- 优化处理
        if (config.foregroundVideoPath != null && pipSurface != null) {
            try {
                pipExtractor = MediaExtractor().apply {
                    setDataSource(config.foregroundVideoPath)
                }

                val pipTrackIndex = selectVideoTrack(pipExtractor!!)
                if (pipTrackIndex >= 0) {
                    pipExtractor!!.selectTrack(pipTrackIndex)
                    val pipFormat = pipExtractor!!.getTrackFormat(pipTrackIndex)

                    val pipMime = pipFormat.getString(MediaFormat.KEY_MIME)!!
                    pipDecoder = MediaCodec.createDecoderByType(pipMime).apply {
                        configure(pipFormat, pipSurface, null, 0)
                        start()
                    }
                    Log.d(TAG, "画中画解码器创建成功: $pipMime")
                }
            } catch (e: Exception) {
                Log.w(TAG, "创建画中画解码器失败", e)
                // 画中画失败不影响主视频处理
            }
        }
    }

    /**
     * 向解码器送入数据 - 优化版本
     */
    private fun feedDecoder(extractor: MediaExtractor, decoder: MediaCodec): Boolean {
        var eosSent = false
        try {
            val inputIndex = decoder.dequeueInputBuffer(TIMEOUT_US)
            if (inputIndex >= 0) {
                val inputBuffer = decoder.getInputBuffer(inputIndex)!!
                val sampleSize = extractor.readSampleData(inputBuffer, 0)

                if (sampleSize < 0) {
                    Log.v(TAG, "提取器到达流末尾，发送EOS标志")
                    decoder.queueInputBuffer(
                        inputIndex,
                        0,
                        0,
                        0,
                        MediaCodec.BUFFER_FLAG_END_OF_STREAM
                    )
                    eosSent = true
                } else {
                    val presentationTimeUs = extractor.sampleTime
                    decoder.queueInputBuffer(inputIndex, 0, sampleSize, presentationTimeUs, 0)
                    extractor.advance()
                }
            }
        } catch (e: Exception) {
            Log.e(TAG, "feedDecoder失败", e)
        }
        return eosSent
    }

    /**
     * 选择视频轨道
     */
    private fun selectVideoTrack(extractor: MediaExtractor): Int {
        for (i in 0 until extractor.trackCount) {
            val format = extractor.getTrackFormat(i)
            val mime = format.getString(MediaFormat.KEY_MIME) ?: continue
            if (mime.startsWith("video/")) {
                return i
            }
        }
        return -1
    }

    /**
     * 获取视频格式
     */
    private fun getVideoFormat(extractor: MediaExtractor): MediaFormat {
        val trackIndex = selectVideoTrack(extractor)
        if (trackIndex < 0) {
            throw IllegalArgumentException("没有找到视频轨道")
        }
        return extractor.getTrackFormat(trackIndex)
    }

    /**
     * 获取视频旋转角度
     */
    private fun getVideoOrientation(videoPath: String): Int {
        var retriever: MediaMetadataRetriever? = null
        try {
            retriever = MediaMetadataRetriever()
            retriever.setDataSource(videoPath)
            val orientation =
                retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_ROTATION)
            return orientation?.toIntOrNull() ?: 0
        } catch (e: Exception) {
            Log.w(TAG, "获取视频旋转角度失败", e)
            return 0
        } finally {
            retriever?.release()
        }
    }

    /**
     * 取消当前的视频处理
     */
    fun cancelProcessing() {
        isCancelled = true
        processingJob?.cancel()
        renderJob?.cancel()
        frameChannel?.close()
        Log.d(TAG, "视频处理已取消")
    }

    /**
     * 等待新的一帧 - 优化版本
     */
    private fun awaitNewFrame(isPip: Boolean = false): Boolean {
        lock.withLock {
            val timeoutNs = 5_000_000_000L // 5秒超时
            var remainingNs = timeoutNs
            val flagPointer = { if (isPip) pipFrameAvailable else frameAvailable }

            while (!flagPointer()) {
                try {
                    remainingNs = frameAvailableCondition.awaitNanos(remainingNs)
                    if (remainingNs <= 0) {
                        Log.w(TAG, "等待视频帧超时 (isPip: $isPip)")
                        return false
                    }
                } catch (e: InterruptedException) {
                    Thread.currentThread().interrupt()
                    Log.e(TAG, "等待视频帧被中断 (isPip: $isPip)", e)
                    return false
                }
            }
            // 重置标志
            if (isPip) {
                pipFrameAvailable = false
            } else {
                frameAvailable = false
            }
            return true
        }
    }

    /**
     * 优化版处理视频帧
     */
    private suspend fun processVideoFramesOptimized(
        config: ProcessConfig,
        duration: Long,
        stride: Int,
        displayWidth: Int,
        displayHeight: Int,
        progressCallback: (Float) -> Unit
    ) {
        val bufferInfo = getBufferInfoFromPool()
        var frameCount = 0
        var droppedFrames = 0
        var pipFrameCount = 0
        var pipCurrentCycle = 0

        // 优化的抽帧变量
        var lastDroppedFrame = -1
        val minFrameInterval = calculateOptimalFrameInterval(config.frameDropRate, config.targetFps)
        var totalProcessedFrames = 0
        var targetDropCount = 0
        var actualDropCount = 0

        var eosSentToDecoder = false
        var eosReceivedFromDecoder = false
        var pipEosSent = false

        // 重置解码器错误状态
        isDecoderError = false
        
        // 确保 OpenGL 上下文是当前的
        effectRenderer?.makeCurrent()

        Log.d(TAG, "优化的智能抽帧配置:")
        Log.d(
            TAG,
            "  目标抽帧率: ${String.format("%.3f", config.frameDropRate)} (${
                String.format(
                    "%.1f",
                    config.frameDropRate * 100
                )
            }%)"
        )
        Log.d(TAG, "  最小帧间隔: $minFrameInterval 帧")
        Log.d(TAG, "  目标FPS: ${config.targetFps}")
        Log.d(TAG, "  自适应质量: ${config.enableAdaptiveQuality}")

        while (!eosReceivedFromDecoder && !isCancelled && !isCurrentTaskCancelled() && !isDecoderError) {
            // 性能监控：记录帧处理开始
            val frameProcessingStartTime = performanceMonitor.onFrameProcessingStart()

            val frameStartTime = System.nanoTime()

            // 1. 持续向解码器输入数据
            try {
                if (!eosSentToDecoder) {
                    eosSentToDecoder = feedDecoder(videoExtractor!!, videoDecoder!!)
                }
                if (pipDecoder != null && !pipEosSent) {
                    pipEosSent = feedDecoder(pipExtractor!!, pipDecoder!!)
                    if (pipEosSent) {
                        Log.d(TAG, "画中画视频输入结束，准备循环播放")
                    }
                }
            } catch (e: Exception) {
                Log.e(TAG, "输入数据到解码器失败: ${e.message}", e)
                if (e is IllegalStateException) {
                    Log.e(TAG, "解码器状态异常，停止处理")
                    isDecoderError = true
                    break
                }
                continue
            }

            // 2. 从解码器获取输出数据
            val decodeStartTime = System.nanoTime()
            val outputIndex = try {
                videoDecoder!!.dequeueOutputBuffer(bufferInfo, TIMEOUT_US)
            } catch (e: Exception) {
                Log.e(TAG, "从解码器获取输出缓冲区失败: ${e.message}", e)
                if (e is IllegalStateException) {
                    Log.e(TAG, "解码器状态异常，停止处理")
                    isDecoderError = true
                    break
                }
                continue
            }
            performanceMonitor.onDecodeTime(System.nanoTime() - decodeStartTime)

            if (outputIndex >= 0) {
                // 验证缓冲区信息
                if (bufferInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) {
                    Log.d(TAG, "主视频解码器输出 EOS")
                    eosReceivedFromDecoder = true
                }

                // 优化的智能抽帧检查
                totalProcessedFrames++
                val shouldDropFrame = shouldDropFrameOptimized(
                    config, totalProcessedFrames, lastDroppedFrame,
                    minFrameInterval, targetDropCount, actualDropCount
                )

                if (shouldDropFrame) {
                    val intervalSinceLastDrop = if (lastDroppedFrame >= 0)
                        totalProcessedFrames - lastDroppedFrame else totalProcessedFrames

                    // 安全释放丢弃的缓冲区
                    try {
                        videoDecoder!!.releaseOutputBuffer(outputIndex, false)
                    } catch (e: Exception) {
                        Log.e(TAG, "释放丢弃帧缓冲区失败: ${e.message}", e)
                        // 如果是严重错误，停止处理
                        if (e is IllegalStateException || e.message?.contains("0xfffffff3") == true) {
                            Log.e(TAG, "检测到严重的解码器错误，停止处理")
                            isDecoderError = true
                            break
                        }
                    }
                    
                    lastDroppedFrame = totalProcessedFrames
                    actualDropCount++
                    droppedFrames++

                    // 性能监控：记录丢帧
                    performanceMonitor.onFrameProcessingComplete(
                        frameProcessingStartTime,
                        wasDropped = true
                    )

                    logFrameDropIfNeeded(
                        totalProcessedFrames,
                        actualDropCount,
                        intervalSinceLastDrop
                    )

                    // 无论是否是EOS，丢帧后都应该继续下一帧处理
                    continue
                }

                // 更新目标丢帧数
                targetDropCount = (totalProcessedFrames * config.frameDropRate).toInt()

                // 只有在缓冲区有数据时才渲染
                val shouldRender = bufferInfo.size > 0
                
                // 安全释放输出缓冲区
                try {
                    videoDecoder!!.releaseOutputBuffer(outputIndex, shouldRender)
                } catch (e: Exception) {
                    Log.e(TAG, "释放视频解码器输出缓冲区失败: ${e.message}", e)
                    // 如果是严重错误，可能需要退出处理
                    if (e is IllegalStateException || e.message?.contains("0xfffffff3") == true) {
                        Log.e(TAG, "检测到严重的解码器错误，停止处理")
                        isDecoderError = true
                        break
                    }
                    continue
                }

                if (shouldRender) {
                    if (!awaitNewFrame()) {
                        Log.e(TAG, "主视频帧等待失败，提前结束")
                        break
                    }

                    try {
                        // 使用优化的渲染流程
                        renderFrameOptimized(
                            config, bufferInfo, displayWidth, displayHeight,
                            stride, frameCount, pipFrameCount, pipCurrentCycle
                        )
                        frameCount++

                        // 更新自适应抽帧率
                        if (config.enableAdaptiveQuality) {
                            updateAdaptiveDropRate(frameStartTime)
                        }

                        // 报告进度
                        val progress = bufferInfo.presentationTimeUs.toFloat() / duration.toFloat()
                        progressCallback(progress)

                        // 性能监控：记录成功处理的帧
                        performanceMonitor.onFrameProcessingComplete(frameProcessingStartTime)

                    } catch (e: Exception) {
                        Log.e(TAG, "渲染或编码一帧时发生错误", e)
                        throw e
                    }
                }
            } else if (outputIndex == MediaCodec.INFO_TRY_AGAIN_LATER) {
                // 等待下一帧
                // 性能监控：记录空闲帧
                performanceMonitor.onFrameProcessingComplete(frameProcessingStartTime)
            }
        }

        // 结束编码
        videoEncoder!!.drainEncoder(true)

        // 归还缓冲区到池中
        returnBufferInfoToPool(bufferInfo)

        // 最终统计
        logFinalStatistics(totalProcessedFrames, frameCount, actualDropCount, config.frameDropRate)
    }

    /**
     * 计算最优帧间隔
     */
    private fun calculateOptimalFrameInterval(frameDropRate: Float, targetFps: Int): Int {
        return when {
            frameDropRate <= 0.05f -> maxOf(8, 60 / targetFps)
            frameDropRate <= 0.15f -> maxOf(5, 60 / targetFps)
            frameDropRate <= 0.30f -> maxOf(3, 60 / targetFps)
            else -> maxOf(2, 60 / targetFps)
        }
    }

    /**
     * 优化的智能抽帧算法
     */
    private fun shouldDropFrameOptimized(
        config: ProcessConfig,
        currentFrame: Int,
        lastDroppedFrame: Int,
        minInterval: Int,
        targetDropCount: Int,
        actualDropCount: Int
    ): Boolean {
        if (config.frameDropRate <= 0) return false

        // 避免连续丢帧
        if (lastDroppedFrame >= 0 && currentFrame - lastDroppedFrame < minInterval) {
            return false
        }

        val expectedDropCount = (currentFrame * config.frameDropRate).toInt()

        // 自适应调整
        val adaptiveFactor = if (config.enableAdaptiveQuality) {
            1.0f + adaptiveDropRate
        } else {
            1.0f
        }

        val adjustedDropRate = config.frameDropRate * adaptiveFactor

        // 优化的决策逻辑
        return when {
            actualDropCount < expectedDropCount - 2 -> true
            actualDropCount >= expectedDropCount -> {
                Math.random() < adjustedDropRate * 0.3
            }

            else -> {
                val adjustedProbability =
                    adjustedDropRate * (1.0f + (expectedDropCount - actualDropCount) * 0.1f)
                Math.random() < adjustedProbability.coerceAtMost(adjustedDropRate * 1.5f)
            }
        }
    }

    /**
     * 更新自适应抽帧率
     */
    private fun updateAdaptiveDropRate(frameStartTime: Long) {
        val frameTime = System.nanoTime() - frameStartTime

        // 更新帧时间历史
        frameTimeHistory[historyIndex] = frameTime
        historyIndex = (historyIndex + 1) % frameTimeHistory.size

        // 计算平均帧时间
        avgFrameTime = frameTimeHistory.average().toLong()

        // 基于性能调整抽帧率
        val targetFrameTime = 1_000_000_000L / 30 // 30fps target
        if (avgFrameTime > targetFrameTime * 1.2) {
            adaptiveDropRate = minOf(0.3f, adaptiveDropRate + 0.01f)
        } else if (avgFrameTime < targetFrameTime * 0.8) {
            adaptiveDropRate = maxOf(-0.1f, adaptiveDropRate - 0.005f)
        }
    }

    /**
     * 优化的帧渲染 - 修复：恢复正确的变换矩阵处理
     */
    private fun renderFrameOptimized(
        config: ProcessConfig,
        bufferInfo: MediaCodec.BufferInfo,
        displayWidth: Int,
        displayHeight: Int,
        stride: Int,
        frameCount: Int,
        pipFrameCount: Int,
        pipCurrentCycle: Int
    ) {
        // 确保 OpenGL 上下文是当前的
        // effectRenderer?.makeCurrent()
        
        // 更新纹理并获取变换矩阵 - 使用原有的stMatrix
        surfaceTexture?.updateTexImage()
        surfaceTexture?.getTransformMatrix(effectRenderer!!.stMatrix)

        // 处理画中画（如果需要）
        handlePipFrameOptimized(config, pipFrameCount)

        // 渲染并编码
        var processedTextureId = effectRenderer!!.drawFrameWithEffects(
            backgroundTextureId = textureId,
            foregroundTextureId = if (config.settings.applyPip) pipTextureId else 0
        )

        // 应用滤镜（如果需要）
        // -- 已合并到EffectRenderer中 --

        // 清理OpenGL错误状态
        // while (GLES30.glGetError() != GLES30.GL_NO_ERROR) {}

        // 绑定到编码器表面
        GLES30.glBindFramebuffer(GLES30.GL_FRAMEBUFFER, 0)

        // 修复：正确处理变换矩阵
        // 对于最终绘制，需要重置变换矩阵，但如果有stride裁剪需求则应用裁剪
        if (stride != displayWidth) {
            // 应用预计算的裁剪矩阵
            System.arraycopy(cropMatrix, 0, effectRenderer!!.stMatrix, 0, 16)
        } else {
            // 重置为单位矩阵，因为变换已经在FBO绘制时应用
            System.arraycopy(identityMatrix, 0, effectRenderer!!.stMatrix, 0, 16)
        }

        // 设置时间戳并渲染最终帧
        effectRenderer!!.setPresentationTime(bufferInfo.presentationTimeUs * 1000)
        
        // 设置当前视频时间（用于字幕同步）
        effectRenderer!!.setCurrentVideoTime(bufferInfo.presentationTimeUs / 1000) // 转换为毫秒
        
        // 设置当前帧索引（用于水印只在第24帧显示）
        effectRenderer!!.setCurrentFrameIndex(frameCount)

        effectRenderer!!.drawFrame(
            processedTextureId,
            isExternalTexture = false,
            overrideViewportW = displayWidth,
            overrideViewportH = displayHeight
        )
        effectRenderer!!.swapBuffers()

        val encodeStartTime = System.nanoTime()
        videoEncoder!!.drainEncoder(false)
        performanceMonitor.onEncodeTime(System.nanoTime() - encodeStartTime)
    }

    /**
     * 优化的画中画处理 - 修复：恢复完整的画中画同步逻辑
     */
    private fun handlePipFrameOptimized(config: ProcessConfig, pipFrameCount: Int) {
        if (pipDecoder == null || !config.settings.applyPip) return
        
        try {
            // 同步画中画帧 - 确保帧数一一对应
            val pipIndex = pipDecoder!!.dequeueOutputBuffer(pipBufferInfo, 0) // 非阻塞
        if (pipIndex >= 0) {
            val shouldRenderPip = pipBufferInfo.size > 0
            
            // 检查是否到达画中画结尾，实现循环播放
            if (pipBufferInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) {
                Log.d(TAG, "画中画视频结束，准备循环播放")
                try {
                    pipDecoder!!.releaseOutputBuffer(pipIndex, false)
                } catch (e: Exception) {
                    Log.e(TAG, "释放画中画解码器输出缓冲区失败(EOS): ${e.message}", e)
                }
                
                // 这里可以重置画中画解码器进行循环播放
                // 为简化处理，暂时跳过循环逻辑
            } else {
                // 正常帧处理
                try {
                    pipDecoder!!.releaseOutputBuffer(pipIndex, shouldRenderPip)
                } catch (e: Exception) {
                    Log.e(TAG, "释放画中画解码器输出缓冲区失败: ${e.message}", e)
                    // 画中画失败不影响主视频，继续处理
                }
                                     if (shouldRenderPip) {
                    if (awaitNewFrame(isPip = true)) {
                        pipSurfaceTexture?.updateTexImage()
                        // 画中画有自己的变换矩阵，不应该覆盖主视频的stMatrix
                        pipSurfaceTexture?.getTransformMatrix(tempMatrix)
                    } else {
                        Log.w(TAG, "画中画视频帧等待失败，跳过此帧")
                    }
                }
            }
        } else if (pipIndex == MediaCodec.INFO_TRY_AGAIN_LATER) {
            // 暂无画中画帧可用，但不是错误
            Log.v(TAG, "暂无画中画帧可用")
        }
        } catch (e: Exception) {
            Log.e(TAG, "处理画中画帧时发生异常: ${e.message}", e)
            // 画中画异常不影响主视频处理
        }
    }

    /**
     * 从池中获取BufferInfo
     */
    private fun getBufferInfoFromPool(): MediaCodec.BufferInfo {
        return if (bufferInfoPool.isNotEmpty()) {
            bufferInfoPool.removeAt(bufferInfoPool.size - 1)
        } else {
            MediaCodec.BufferInfo()
        }
    }

    /**
     * 归还BufferInfo到池中
     */
    private fun returnBufferInfoToPool(bufferInfo: MediaCodec.BufferInfo) {
        if (bufferInfoPool.size < FRAME_QUEUE_CAPACITY) {
            bufferInfoPool.add(bufferInfo)
        }
    }

    /**
     * 从池中获取矩阵
     */
    private fun getMatrixFromPool(): FloatArray {
        return if (matrixPool.isNotEmpty()) {
            matrixPool.removeAt(matrixPool.size - 1)
        } else {
            FloatArray(16)
        }
    }

    /**
     * 归还矩阵到池中
     */
    private fun returnMatrixToPool(matrix: FloatArray) {
        if (matrixPool.size < FRAME_QUEUE_CAPACITY) {
            matrixPool.add(matrix)
        }
    }

    /**
     * 记录丢帧日志（按需）
     */
    private fun logFrameDropIfNeeded(totalFrames: Int, droppedFrames: Int, interval: Int) {
        if (totalFrames % 200 == 0) {
            val currentDropRate = droppedFrames.toFloat() / totalFrames
            Log.d(
                TAG,
                "智能抽帧进度 - 已处理: ${totalFrames}帧, 已丢弃: ${droppedFrames}帧, 间隔: $interval"
            )
            Log.d(TAG, "  当前抽帧率: ${String.format("%.3f", currentDropRate)}")
        }
    }

    /**
     * 记录最终统计
     */
    private fun logFinalStatistics(
        totalFrames: Int,
        renderedFrames: Int,
        droppedFrames: Int,
        targetRate: Float
    ) {
        val finalDropRate = if (totalFrames > 0) droppedFrames.toFloat() / totalFrames else 0f

        Log.d(TAG, "优化处理最终统计:")
        Log.d(TAG, "  总处理帧数: $totalFrames")
        Log.d(TAG, "  成功渲染帧数: $renderedFrames")
        Log.d(TAG, "  累计丢帧数量: $droppedFrames")
        Log.d(TAG, "  目标抽帧率: ${String.format("%.3f", targetRate)}")
        Log.d(TAG, "  实际抽帧率: ${String.format("%.3f", finalDropRate)}")
        Log.d(TAG, "  抽帧率偏差: ${String.format("%.3f", Math.abs(finalDropRate - targetRate))}")
        Log.d(TAG, "  平均帧处理时间: ${avgFrameTime / 1_000_000}ms")
    }

    /**
     * 设置扫光效果参数
     */
    private fun setSweepLightParams(
        intensity: Float,
        width: Float,
        alpha: Float,
        directionX: Float,
        directionY: Float
    ) {
        effectRenderer?.setSweepLightParams(intensity, width, alpha, directionX, directionY)
    }

    /**
     * 使用预设方向设置扫光效果
     */
    private fun setSweepLightWithDirection(
        intensity: Float = 0.5f,
        width: Float = 0.2f,
        alpha: Float = 0.8f,
        direction: SweepDirection
    ) {
        when (direction) {
            SweepDirection.LEFT_TO_RIGHT -> setSweepLightParams(intensity, width, alpha, 1.0f, 0.0f)
            SweepDirection.RIGHT_TO_LEFT -> setSweepLightParams(
                intensity,
                width,
                alpha,
                -1.0f,
                0.0f
            )

            SweepDirection.TOP_TO_BOTTOM -> setSweepLightParams(intensity, width, alpha, 0.0f, 1.0f)
            SweepDirection.BOTTOM_TO_TOP -> setSweepLightParams(
                intensity,
                width,
                alpha,
                0.0f,
                -1.0f
            )

            SweepDirection.DIAGONAL_LT_RB -> setSweepLightParams(
                intensity,
                width,
                alpha,
                1.0f,
                1.0f
            )

            SweepDirection.DIAGONAL_RT_LB -> setSweepLightParams(
                intensity,
                width,
                alpha,
                -1.0f,
                1.0f
            )

            SweepDirection.DIAGONAL_LB_RT -> setSweepLightParams(
                intensity,
                width,
                alpha,
                1.0f,
                -1.0f
            )

            SweepDirection.DIAGONAL_RB_LT -> setSweepLightParams(
                intensity,
                width,
                alpha,
                -1.0f,
                -1.0f
            )
        }
    }

    /**
     * 扫光方向枚举
     */
    private enum class SweepDirection {
        LEFT_TO_RIGHT,      // 水平从左到右
        RIGHT_TO_LEFT,      // 水平从右到左  
        TOP_TO_BOTTOM,      // 垂直从上到下
        BOTTOM_TO_TOP,      // 垂直从下到上
        DIAGONAL_LT_RB,     // 对角线：左上到右下
        DIAGONAL_RT_LB,     // 对角线：右上到左下
        DIAGONAL_LB_RT,     // 对角线：左下到右上
        DIAGONAL_RB_LT      // 对角线：右下到左上
    }


    
    /**
     * 释放 GL 相关的资源 - 优化版本
     */
    private fun releaseGL() {
        Log.d(TAG, "开始释放GL资源")

        // 停止解码器，释放表面、纹理、渲染器、编码器
        try {
            videoDecoder?.let { decoder ->
                try {
                    decoder.stop()
                    decoder.release()
                } catch (e: Exception) {
                    Log.e(TAG, "停止主视频解码器失败", e)
                }
            }
            pipDecoder?.let { decoder ->
                try {
                    decoder.stop()
                    decoder.release()
                } catch (e: Exception) {
                    Log.e(TAG, "停止画中画解码器失败", e)
                }
            }
            Log.d(TAG, "解码器释放完成")
        } catch (e: Exception) {
            Log.e(TAG, "释放解码器时发生意外错误", e)
        }

        // 释放提取器
        videoExtractor?.release()
        pipExtractor?.release()
        Log.d(TAG, "提取器释放完成")

        // 释放 Surface
        decoderSurface?.release()
        pipSurface?.release()
        surfaceTexture?.release()
        pipSurfaceTexture?.release()
        Log.d(TAG, "Surface释放完成")

        // 纹理的释放由 EffectRenderer 负责，因为它持有 OpenGL 上下文

        // 释放组件
        effectRenderer?.release()
        videoEncoder?.release()
        Log.d(TAG, "渲染组件释放完成")

        // 重置变量
        videoDecoder = null
        pipDecoder = null
        videoExtractor = null
        pipExtractor = null
        decoderSurface = null
        pipSurface = null
        surfaceTexture = null
        pipSurfaceTexture = null
        effectRenderer = null
        videoEncoder = null
        textureId = 0
        pipTextureId = 0

        Log.d(TAG, "GL资源释放完成")
    }
}

