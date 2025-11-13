package com.chanke.creation

import android.util.Log
import kotlinx.coroutines.*
import java.util.concurrent.atomic.AtomicLong
import java.util.concurrent.atomic.AtomicInteger

/**
 * 视频处理器性能监控器
 * 提供实时性能监控、统计和优化建议
 */
class VideoProcessorPerformanceMonitor {
    
    companion object {
        private const val TAG = "VideoPerformanceMonitor"
        private const val MONITORING_INTERVAL_MS = 1000L // 1秒监控间隔
    }
    
    // ============ 性能指标 ============
    
    private val totalFramesProcessed = AtomicLong(0)
    private val totalFramesDropped = AtomicLong(0)
    private val totalRenderTime = AtomicLong(0) // 纳秒
    private val totalDecodeTime = AtomicLong(0) // 纳秒
    private val totalEncodeTime = AtomicLong(0) // 纳秒
    
    private val currentFps = AtomicInteger(0)
    private val peakMemoryUsage = AtomicLong(0) // 字节
    private val avgFrameProcessingTime = AtomicLong(0) // 纳秒
    
    // ============ 时间记录 ============
    
    private var monitoringStartTime = 0L
    private var lastFrameTime = 0L
    private val frameTimeHistory = LongArray(60) // 记录最近60帧的时间
    private var historyIndex = 0
    
    // ============ 性能统计 ============
    
    private var monitoringJob: Job? = null
    private var isMonitoring = false
    
    /**
     * 开始性能监控
     */
    fun startMonitoring() {
        if (isMonitoring) return
        
        isMonitoring = true
        monitoringStartTime = System.nanoTime()
        
        monitoringJob = CoroutineScope(Dispatchers.IO).launch {
            while (isMonitoring) {
                try {
                    collectPerformanceMetrics()
                    logPerformanceStatistics()
                    delay(MONITORING_INTERVAL_MS)
                } catch (e: CancellationException) {
                    Log.d(TAG, "Performance monitoring job was cancelled as expected.")
                    break // Exit the loop when cancelled
                } catch (e: Exception) {
                    Log.e(TAG, "性能监控出错", e)
                }
            }
        }
        
        Log.d(TAG, "性能监控已启动")
    }
    
    /**
     * 停止性能监控
     */
    fun stopMonitoring() {
        isMonitoring = false
        monitoringJob?.cancel()
        monitoringJob = null
        
        // 输出最终统计报告
        logFinalReport()
        
        Log.d(TAG, "性能监控已停止")
    }
    
    /**
     * 记录帧处理开始
     */
    fun onFrameProcessingStart(): Long {
        return System.nanoTime()
    }
    
    /**
     * 记录帧处理完成
     */
    fun onFrameProcessingComplete(startTime: Long, wasDropped: Boolean = false) {
        val endTime = System.nanoTime()
        val processingTime = endTime - startTime
        
        totalFramesProcessed.incrementAndGet()
        totalRenderTime.addAndGet(processingTime)
        
        if (wasDropped) {
            totalFramesDropped.incrementAndGet()
        }
        
        // 更新帧时间历史
        frameTimeHistory[historyIndex] = processingTime
        historyIndex = (historyIndex + 1) % frameTimeHistory.size
        
        // 更新平均处理时间
        val avgTime = frameTimeHistory.average().toLong()
        avgFrameProcessingTime.set(avgTime)
        
        lastFrameTime = endTime
    }
    
    /**
     * 记录解码时间
     */
    fun onDecodeTime(decodeTimeNs: Long) {
        totalDecodeTime.addAndGet(decodeTimeNs)
    }
    
    /**
     * 记录编码时间
     */
    fun onEncodeTime(encodeTimeNs: Long) {
        totalEncodeTime.addAndGet(encodeTimeNs)
    }
    
    /**
     * 记录内存使用
     */
    fun onMemoryUsage(memoryBytes: Long) {
        if (memoryBytes > peakMemoryUsage.get()) {
            peakMemoryUsage.set(memoryBytes)
        }
    }
    
    /**
     * 收集性能指标
     */
    private fun collectPerformanceMetrics() {
        val runtime = Runtime.getRuntime()
        val usedMemory = runtime.totalMemory() - runtime.freeMemory()
        onMemoryUsage(usedMemory)
        
        // 计算当前FPS
        val currentTime = System.nanoTime()
        val elapsedTime = (currentTime - monitoringStartTime) / 1_000_000_000.0 // 转换为秒
        val processedFrames = totalFramesProcessed.get()
        
        if (elapsedTime > 0) {
            val fps = (processedFrames / elapsedTime).toInt()
            currentFps.set(fps)
        }
    }
    
    /**
     * 记录性能统计日志
     */
    private fun logPerformanceStatistics() {

        val processed = totalFramesProcessed.get()
        val dropped = totalFramesDropped.get()
        val fps = currentFps.get()
        val avgFrameTime = avgFrameProcessingTime.get() / 1_000_000 // 转换为毫秒
        val dropRate = if (processed > 0) (dropped.toFloat() / processed * 100) else 0f
        val memoryMB = peakMemoryUsage.get() / (1024 * 1024)
        
        Log.d(TAG, "性能统计:")
        Log.d(TAG, "  FPS: $fps")
        Log.d(TAG, "  已处理帧数: $processed")
        Log.d(TAG, "  丢帧数: $dropped (${String.format("%.2f", dropRate)}%)")
        Log.d(TAG, "  平均帧处理时间: ${avgFrameTime}ms")
        Log.d(TAG, "  峰值内存使用: ${memoryMB}MB")
        
        // 性能预警
        if (avgFrameTime > 33) { // 30fps基准
            Log.w(TAG, "性能预警: 帧处理时间过长 (${avgFrameTime}ms)")
        }
        if (dropRate > 10f) {
            Log.w(TAG, "性能预警: 丢帧率过高 (${String.format("%.2f", dropRate)}%)")
        }
        if (memoryMB > 512) {
            Log.w(TAG, "性能预警: 内存使用过多 (${memoryMB}MB)")
        }
    }
    
    /**
     * 记录最终报告
     */
    private fun logFinalReport() {
        val totalTime = (System.nanoTime() - monitoringStartTime) / 1_000_000_000.0 // 秒
        val processed = totalFramesProcessed.get()
        val dropped = totalFramesDropped.get()
        val renderTime = totalRenderTime.get() / 1_000_000 // 毫秒
        val decodeTime = totalDecodeTime.get() / 1_000_000 // 毫秒
        val encodeTime = totalEncodeTime.get() / 1_000_000 // 毫秒
        val avgFps = if (totalTime > 0) processed / totalTime else 0.0
        val dropRate = if (processed > 0) (dropped.toFloat() / processed * 100) else 0f
        
        Log.i(TAG, "========== 最终性能报告 ==========")
        Log.i(TAG, "总处理时间: ${String.format("%.2f", totalTime)}秒")
        Log.i(TAG, "总处理帧数: $processed")
        Log.i(TAG, "总丢帧数: $dropped")
        Log.i(TAG, "平均FPS: ${String.format("%.2f", avgFps)}")
        Log.i(TAG, "丢帧率: ${String.format("%.2f", dropRate)}%")
        Log.i(TAG, "总渲染时间: ${renderTime}ms")
        Log.i(TAG, "总解码时间: ${decodeTime}ms")
        Log.i(TAG, "总编码时间: ${encodeTime}ms")
        Log.i(TAG, "峰值内存使用: ${peakMemoryUsage.get() / (1024 * 1024)}MB")
        Log.i(TAG, "================================")
    }

    /**
     * 重置所有统计数据
     */
    fun reset() {
        totalFramesProcessed.set(0)
        totalFramesDropped.set(0)
        totalRenderTime.set(0)
        totalDecodeTime.set(0)
        totalEncodeTime.set(0)
        currentFps.set(0)
        peakMemoryUsage.set(0)
        avgFrameProcessingTime.set(0)
        historyIndex = 0
        frameTimeHistory.fill(0)
        
        Log.d(TAG, "性能监控数据已重置")
    }
} 