package com.chanke.creation

import android.media.*
import android.opengl.EGL14
import android.opengl.EGLContext
import android.opengl.GLES30
import android.os.Build
import android.util.Log
import android.view.Surface
import java.io.File
import java.nio.ByteBuffer

/**
 * 视频编码器，支持 Surface 输入和 H.264/H.265 编码
 */
class VideoEncoder(
    private val outputPath: String,
    private val width: Int,
    private val height: Int,
    private val bitRate: Int = 6_000_000,
    private val frameRate: Int = 30,
    private val iFrameInterval: Int = 1,
    private val orientationHint: Int = 0
) {
    
    companion object {
        private const val TAG = "VideoEncoder"
        private const val TIMEOUT_US = 10000L
        
        // 编码器类型
        enum class CodecType {
            H264,
            H265
        }
    }
    
    private var encoder: MediaCodec? = null
    private var muxer: MediaMuxer? = null
    private var inputSurface: Surface? = null
    private var eglContext: EGLContext? = null
    
    private var videoTrackIndex = -1
    private var audioTrackIndex = -1
    private var muxerStarted = false
    
    private val bufferInfo = MediaCodec.BufferInfo()
    private var frameCount = 0
    
    // 编码配置
    private val codecType = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
        CodecType.H265
    } else {
        CodecType.H264
    }
    
    /**
     * 准备编码器
     * @param sharedContext 共享的 OpenGL 上下文
     */
    fun prepare(sharedContext: EGLContext? = null): Surface {
        try {
            // 创建 MediaFormat
            val format = createVideoFormat()
            
            // 创建编码器 - 使用 H264
            val mimeType = MediaFormat.MIMETYPE_VIDEO_AVC
            
            encoder = MediaCodec.createEncoderByType(mimeType).apply {
                configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
                inputSurface = createInputSurface()
                start()
            }
            
            // 创建 Muxer
            muxer = MediaMuxer(outputPath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
            muxer?.setOrientationHint(orientationHint)
            
            // 保存共享上下文
            eglContext = sharedContext
            
            Log.d(TAG, "编码器准备完成: ${width}x${height}@${frameRate}fps, 码率: ${bitRate/1000}kbps")
            
            return inputSurface!!
        } catch (e: Exception) {
            Log.e(TAG, "编码器初始化失败", e)
            // 尝试使用更保守的配置
            return prepareWithFallback(sharedContext)
        }
    }
    
    /**
     * 使用降级配置准备编码器
     */
    private fun prepareWithFallback(sharedContext: EGLContext? = null): Surface {
        Log.w(TAG, "使用降级配置重试编码器初始化")
        
        // 使用更保守的参数
        val format = MediaFormat.createVideoFormat(MediaFormat.MIMETYPE_VIDEO_AVC, width, height).apply {
            setInteger(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatSurface)
            setInteger(MediaFormat.KEY_BIT_RATE, bitRate / 2) // 降低码率
            setInteger(MediaFormat.KEY_FRAME_RATE, 30.coerceAtMost(frameRate)) // 限制帧率
            setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 1)
        }
        
        encoder = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_VIDEO_AVC).apply {
            configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
            inputSurface = createInputSurface()
            start()
        }
        
        muxer = MediaMuxer(outputPath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        muxer?.setOrientationHint(orientationHint)
        eglContext = sharedContext
        
        Log.d(TAG, "编码器准备完成（降级模式）: ${width}x${height}@${frameRate}fps, 码率: ${bitRate/2/1000}kbps")
        
        return inputSurface!!
    }
    
    /**
     * 创建视频格式
     */
    private fun createVideoFormat(): MediaFormat {
        // 优先使用 H264，兼容性更好
        val mimeType = MediaFormat.MIMETYPE_VIDEO_AVC
        
        return MediaFormat.createVideoFormat(mimeType, width, height).apply {
            // 颜色格式
            setInteger(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatSurface)
            
            // 码率设置
            setInteger(MediaFormat.KEY_BIT_RATE, bitRate)
            setInteger(MediaFormat.KEY_FRAME_RATE, frameRate)
            setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, iFrameInterval)
            
            // 使用兼容性更好的配置
            try {
                // 只在支持的设备上设置 Profile 和 Level
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    setInteger(MediaFormat.KEY_PROFILE, MediaCodecInfo.CodecProfileLevel.AVCProfileBaseline)
                    setInteger(MediaFormat.KEY_LEVEL, MediaCodecInfo.CodecProfileLevel.AVCLevel31)
                }
            } catch (e: Exception) {
                Log.w(TAG, "设置 Profile/Level 失败，使用默认值", e)
            }
        }
    }
    
    /**
     * 添加音频轨道
     */
    fun addAudioTrack(format: MediaFormat): Int {
        if (muxerStarted) {
            throw IllegalStateException("Muxer 已经启动，无法添加轨道")
        }
        
        audioTrackIndex = muxer?.addTrack(format) ?: -1
        checkAndStartMuxer()
        return audioTrackIndex
    }
    
    /**
     * 检查并启动 Muxer
     */
    private fun checkAndStartMuxer() {
        if (!muxerStarted && videoTrackIndex >= 0) {
            muxer?.start()
            muxerStarted = true
            Log.d(TAG, "Muxer 已启动")
        }
    }
    
    /**
     * 编码一帧
     * @param endOfStream 是否是最后一帧
     */
    fun drainEncoder(endOfStream: Boolean) {
        if (endOfStream) {
            encoder?.signalEndOfInputStream()
        }
        
        while (true) {
            val encoderStatus = encoder?.dequeueOutputBuffer(bufferInfo, TIMEOUT_US) ?: break
            
            when {
                encoderStatus == MediaCodec.INFO_TRY_AGAIN_LATER -> {
                    // 没有可用的输出缓冲区
                    if (!endOfStream) {
                        break
                    }
                }
                encoderStatus == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                    // 输出格式变化
                    if (muxerStarted) {
                        throw RuntimeException("格式变化两次")
                    }
                    
                    val newFormat = encoder?.outputFormat
                    Log.d(TAG, "编码器输出格式: $newFormat")
                    
                    videoTrackIndex = muxer?.addTrack(newFormat!!) ?: -1
                    checkAndStartMuxer()
                }
                encoderStatus < 0 -> {
                    Log.w(TAG, "意外的编码器状态: $encoderStatus")
                }
                else -> {
                    // 获得编码后的数据
                    val encodedData = encoder?.getOutputBuffer(encoderStatus)
                        ?: throw RuntimeException("编码器输出缓冲区为空")
                    
                    if (bufferInfo.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG != 0) {
                        // 配置数据，不是媒体数据
                        bufferInfo.size = 0
                    }
                    
                    if (bufferInfo.size != 0) {
                        if (!muxerStarted) {
                            throw RuntimeException("Muxer 未启动")
                        }
                        
                        // 调整 ByteBuffer 位置
                        encodedData.position(bufferInfo.offset)
                        encodedData.limit(bufferInfo.offset + bufferInfo.size)
                        
                        // 写入 Muxer
                        muxer?.writeSampleData(videoTrackIndex, encodedData, bufferInfo)
                        
                        frameCount++
                        if (frameCount % 30 == 0) {
                            Log.d(TAG, "已编码帧数: $frameCount")
                        }
                    }
                    
                    encoder?.releaseOutputBuffer(encoderStatus, false)
                    
                    if (bufferInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) {
                        Log.d(TAG, "编码结束")
                        break
                    }
                }
            }
        }
    }
    
    /**
     * 写入音频数据
     */
    fun writeAudioSample(buffer: ByteBuffer, bufferInfo: MediaCodec.BufferInfo) {
        if (!muxerStarted || audioTrackIndex < 0) {
            Log.w(TAG, "无法写入音频: muxerStarted=$muxerStarted, audioTrackIndex=$audioTrackIndex")
            return
        }
        
        muxer?.writeSampleData(audioTrackIndex, buffer, bufferInfo)
    }
    
    /**
     * 获取输入 Surface
     */
    fun getInputSurface(): Surface? = inputSurface
    
    /**
     * 获取编码的帧数
     */
    fun getFrameCount(): Int = frameCount
    
    /**
     * 释放资源
     */
    fun release() {
        Log.d(TAG, "释放编码器资源")
        
        try {
            encoder?.stop()
            encoder?.release()
            encoder = null
        } catch (e: Exception) {
            Log.e(TAG, "停止编码器失败", e)
        }
        
        try {
            if (muxerStarted) {
                muxer?.stop()
            }
            muxer?.release()
            muxer = null
        } catch (e: Exception) {
            Log.e(TAG, "停止 Muxer 失败", e)
        }
        
        inputSurface?.release()
        inputSurface = null
        
        Log.d(TAG, "编码完成，总帧数: $frameCount")
    }
    
    /**
     * 计算推荐的比特率
     */
    fun calculateBitRate(width: Int, height: Int, frameRate: Int): Int {
        // 基于分辨率和帧率计算推荐码率
        val pixels = width * height
        val bitsPerPixel = when {
            pixels <= 480 * 360 -> 0.15f  // 低分辨率
            pixels <= 1280 * 720 -> 0.12f  // 720p
            pixels <= 1920 * 1080 -> 0.10f // 1080p
            else -> 0.08f // 4K
        }
        
        return (pixels * frameRate * bitsPerPixel).toInt()
    }
}

/**
 * 视频编码任务，处理完整的视频编码流程
 */
class VideoEncodingTask(
    private val outputPath: String,
    private val width: Int,
    private val height: Int,
    private val frameRate: Int = 30
) {
    
    companion object {
        private const val TAG = "VideoEncodingTask"
    }
    
    private lateinit var encoder: VideoEncoder
    private var renderer: GLVideoRenderer? = null
    private var startTime = 0L
    private var frameIndex = 0
    
    /**
     * 开始编码任务
     */
    fun start(sharedContext: EGLContext? = null): Surface {
        // 计算推荐码率
        val bitRate = VideoEncoder(outputPath, width, height).calculateBitRate(width, height, frameRate)
        
        // 创建编码器
        encoder = VideoEncoder(
            outputPath = outputPath,
            width = width,
            height = height,
            bitRate = bitRate,
            frameRate = frameRate
        )
        
        val surface = encoder.prepare(sharedContext)
        
        // 创建渲染器
        renderer = GLVideoRenderer().apply {
            initEGL(surface, sharedContext)
            makeCurrent()
            initGL()
            setViewportSize(width, height)
        }
        
        startTime = System.nanoTime()
        
        return surface
    }
    
    /**
     * 渲染并编码一帧
     */
    fun encodeFrame(textureId: Int): Boolean {
        renderer?.let { r ->
            // 渲染到编码器 Surface
            r.makeCurrent()
            r.drawFrame(textureId)
            
            // 设置时间戳
            val presentationTimeNs = computePresentationTimeNs(frameIndex++)
            // 注意：实际使用时需要通过 JNI 调用 eglPresentationTimeANDROID
            // 这里简化处理，直接使用 MediaCodec 的时间戳机制
            
            // 交换缓冲区
            r.swapBuffers()
            
            // 编码
            encoder.drainEncoder(false)
            
            return true
        }
        
        return false
    }
    
    /**
     * 结束编码
     */
    fun finish() {
        // 发送结束信号
        encoder.drainEncoder(true)
        
        // 释放资源
        renderer?.release()
        encoder.release()
        
        val duration = (System.nanoTime() - startTime) / 1_000_000_000.0
        val fps = frameIndex / duration
        Log.d(TAG, "编码完成: ${frameIndex}帧, 耗时: ${String.format("%.2f", duration)}秒, 平均FPS: ${String.format("%.2f", fps)}")
    }
    
    /**
     * 计算帧的显示时间
     */
    private fun computePresentationTimeNs(frameIndex: Int): Long {
        return frameIndex * 1_000_000_000L / frameRate
    }
    
    /**
     * 添加音频轨道
     */
    fun addAudioTrack(format: MediaFormat): Int {
        return encoder.addAudioTrack(format)
    }
    
    /**
     * 写入音频数据
     */
    fun writeAudioSample(buffer: ByteBuffer, bufferInfo: MediaCodec.BufferInfo) {
        encoder.writeAudioSample(buffer, bufferInfo)
    }
}

// EGL 扩展功能已移除，实际项目中可通过 JNI 实现 