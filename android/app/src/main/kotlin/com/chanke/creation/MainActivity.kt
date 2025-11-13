package com.chanke.creation

import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.util.Log
import com.chanke.creation.bean.EffectNames
import com.chanke.creation.bean.EffectSettings
import com.chanke.creation.bean.SubtitleData
import com.chanke.creation.bean.VideoEffectParam
import kotlinx.coroutines.launch
import kotlinx.coroutines.GlobalScope
import java.io.File
import java.util.concurrent.ConcurrentHashMap
import kotlinx.coroutines.Job

class MainActivity: FlutterActivity() {
    private val CHANNEL = "com.cx.flutter.native/channel"
    private lateinit var aliAuthManager: AliAuthManager
    private lateinit var videoProcessor: VideoEffectProcessor
    private lateinit var douyinSDKPlugin: DouyinSDKPlugin  // 新增：抖音SDK插件
    
    // 任务管理 - 存储taskId与对应的处理任务
    private val taskMap = ConcurrentHashMap<String, Job>()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        videoProcessor = VideoEffectProcessor(this)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // 注册阿里云一键登录管理器
        aliAuthManager = AliAuthManager(this)
        aliAuthManager.setupChannel(flutterEngine)
        
        // 注册抖音SDK插件
        douyinSDKPlugin = DouyinSDKPlugin()
        flutterEngine.plugins.add(douyinSDKPlugin)
        // 设置抖音回调Activity的插件引用
        DouyinEntryActivity.setDouyinPlugin(douyinSDKPlugin)
        
        // 注册友盟SDK插件
        val umengSDKPlugin = UmengSDKPlugin()
        flutterEngine.plugins.add(umengSDKPlugin)
        
        // 注册支付宝支付插件
        val alipayPlugin = AlipayPlugin()
        flutterEngine.plugins.add(alipayPlugin)
        
        // 注册微信支付插件
        // TODO: 重新实现WechatPayPlugin
        // flutterEngine.plugins.add(WechatPayPlugin())
        
        // 注册视频处理方法通道
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            // 处理Flutter端的方法调用
            when (call.method) {
                "navigateDuplicateRemovalp" -> {
                    try {
                        Log.d("MainActivity", "接收到navigateDuplicateRemovalp调用")
                        
                        // 获取参数
                        val bgPath = call.argument<String>("bgPath")
                        val outputPath = call.argument<String>("outputPath")
                        val videoEffectParams = call.argument<String>("selectedRemovalp")
                        val subtitleParams = call.argument<String>("subtitle")
                        val taskId = call.argument<String>("taskId") // 新增：获取taskId参数
                        val localWatermarkPath = call.argument<String>("localWatermarkPath")

                        // 验证必需参数
                        if (bgPath.isNullOrEmpty()) {
                            result.error("INVALID_PARAM", "bgPath不能为空", null)
                            return@setMethodCallHandler
                        }

                        if (outputPath.isNullOrEmpty()) {
                            result.error("INVALID_PARAM", "outputPath不能为空", null)
                            return@setMethodCallHandler
                        }
                        
                        if (taskId.isNullOrEmpty()) {
                            result.error("INVALID_PARAM", "taskId不能为空", null)
                            return@setMethodCallHandler
                        }

                        Log.d("MainActivity", "处理参数: bgPath=$bgPath, outputPath=$outputPath")
                        Log.d("MainActivity", "videoEffectParams=$videoEffectParams")
                        Log.d("MainActivity", "subtitleParams=$subtitleParams")
                        Log.d("MainActivity", "taskId=$taskId")
                        
                        // 检查taskId是否已存在
                        if (taskMap.containsKey(taskId)) {
                            Log.w("MainActivity", "任务ID已存在: $taskId")
                            result.error("TASK_EXISTS", "任务ID已存在: $taskId", null)
                            return@setMethodCallHandler
                        }
                        
                        // 解析视频效果参数
                        val effectParams = if (!videoEffectParams.isNullOrEmpty()) {
                            VideoEffectParam.fromJson(videoEffectParams)
                        } else {
                            emptyList()
                        }
                        
                        // 解析字幕参数
                        val subtitleData = if (!subtitleParams.isNullOrEmpty()) {
                            SubtitleData.fromJson(subtitleParams)
                        } else {
                            null
                        }
                        
                        Log.d("MainActivity", "解析到 ${effectParams.size} 个视频效果参数")
                        if (subtitleData != null) {
                            Log.d("MainActivity", "解析到 ${subtitleData.subtitles.size} 条字幕")
                        }
                        
                        // 构建效果设置
                        val effectSettings = buildEffectSettings(effectParams, subtitleData)
                        
                        // 获取画中画视频路径
                        val pipParam = VideoEffectParam.findByName(effectParams, EffectNames.PIP)
                        val foregroundVideoPath = if (effectSettings.applyPip && pipParam != null) {
                            pipParam.localUrl
                        } else null
                        
                        // 获取滤镜资源路径
                        val filterParam = VideoEffectParam.findByName(effectParams, EffectNames.FILTER)
                        val lutAssetPath = if (effectSettings.applyFilter && filterParam != null) {
                            filterParam.localUrl
                        } else null
                        
                        // 检查水印路径
                        if (!localWatermarkPath.isNullOrEmpty()) {
                            effectSettings.applyWatermark = true
                            Log.d("MainActivity", "水印路径: $localWatermarkPath")
                        }
                        
                        // 构建处理配置
                        val processConfig = VideoEffectProcessor.ProcessConfig(
                            backgroundVideoPath = bgPath,
                            foregroundVideoPath = foregroundVideoPath,
                            outputPath = outputPath,
                            settings = effectSettings,
                            lutAssetPath = lutAssetPath,
                            localWatermarkPath = localWatermarkPath,
                            filterIntensity = 1.0f,
                            originalVolume = 0.8f,
                            frameDropRate = if (effectSettings.applyFrameDrop) 0.2f else 0.0f,
                            enableAdaptiveQuality = true,
                            targetFps = 30,
                            subtitleData = subtitleData
                        )
                        
                        Log.d("MainActivity", "开始处理视频，配置: $processConfig")
                        
                        // 启动视频处理（在协程中进行）
                        val processingJob = GlobalScope.launch {
                            try {
                                videoProcessor.processVideoWithTaskId(taskId, processConfig, effectParams) { progress ->
//                                    Log.v("MainActivity", "视频处理进度: ${(progress * 100).toInt()}%")
                                }
                                
                                // 检查输出文件
                                val outputFile = File(outputPath)
                                if (outputFile.exists() && outputFile.length() > 0) {
                                    Log.d("MainActivity", "视频处理成功，输出文件: $outputPath")
                                    // 在主线程中返回结果
                                    runOnUiThread {
                                        result.success(outputPath)
                                    }
                                } else {
                                    Log.e("MainActivity", "视频处理失败: 输出文件不存在或为空")
                                    runOnUiThread {
                                        result.error("PROCESS_FAILED", "视频处理失败：输出文件无效", null)
                                    }
                                }
                                
                            } catch (e: Exception) {
                                Log.e("MainActivity", "视频处理异常: ${e.message}", e)
                                runOnUiThread {
                                    result.error("PROCESS_ERROR", "视频处理失败: ${e.message}", e.stackTraceToString())
                                }
                            } finally {
                                // 任务完成后从map中移除
                                taskMap.remove(taskId)
                                Log.d("MainActivity", "任务 $taskId 已从任务列表中移除")
                            }
                        }
                        
                        // 将任务添加到map中
                        taskMap[taskId] = processingJob
                        Log.d("MainActivity", "任务 $taskId 已添加到任务列表")
                        
                    } catch (e: Exception) {
                        Log.e("MainActivity", "处理navigateDuplicateRemovalp调用失败: ${e.message}", e)
                        result.error("CALL_ERROR", "处理调用失败: ${e.message}", e.stackTraceToString())
                    }
                }

                "cancelDuplicateRemovalp" -> {
                    try {
                        Log.d("MainActivity", "接收到cancelDuplicateRemovalp调用")
                        
                        // 获取taskId参数
                        val taskId = call.argument<String>("taskId")
                        
                        if (taskId.isNullOrEmpty()) {
                            result.error("INVALID_PARAM", "taskId不能为空", null)
                            return@setMethodCallHandler
                        }
                        
                        Log.d("MainActivity", "准备取消任务: $taskId")
                        
                        // 查找并取消对应的任务
                        val job = taskMap[taskId]
                        if (job != null) {
                            // 取消协程任务
                            job.cancel()
                            
                            // 通知VideoProcessor取消处理
                            videoProcessor.cancelTask(taskId)
                            
                            // 从任务列表中移除
                            taskMap.remove(taskId)
                            
                            Log.d("MainActivity", "✅ 已成功取消任务: $taskId")
                            result.success("任务已取消: $taskId")
                        } else {
                            Log.w("MainActivity", "⚠️ 未找到任务: $taskId")
                            result.error("TASK_NOT_FOUND", "未找到对应的任务: $taskId", null)
                        }
                        
                    } catch (e: Exception) {
                        Log.e("MainActivity", "取消任务失败: ${e.message}", e)
                        result.error("CANCEL_ERROR", "取消任务失败: ${e.message}", e.stackTraceToString())
                    }
                }

                else -> {
                    Log.d("MainActivity", "未处理的方法调用: ${call.method}")
                    result.notImplemented()
                }
            }
        }
    }
    
    /**
     * 根据视频效果参数构建EffectSettings
     */
    private fun buildEffectSettings(effectParams: List<VideoEffectParam>, subtitleData: SubtitleData?): EffectSettings {
        val settings = EffectSettings()
        
        Log.d("MainActivity", "开始构建效果设置，共 ${effectParams.size} 个效果参数")
        
        for (param in effectParams) {
            when (param.name) {
                EffectNames.PIP -> {
                    val available = VideoEffectParam.isResourceAvailable(param.localUrl)
                    settings.applyPip = available
                    Log.d("MainActivity", "画中画效果: ${if (available) "启用" else "禁用"} (资源: ${param.localUrl})")
                }
                
                EffectNames.FILTER -> {
                    val available = VideoEffectParam.isResourceAvailable(param.localUrl)
                    settings.applyFilter = available
                    Log.d("MainActivity", "滤镜效果: ${if (available) "启用" else "禁用"} (资源: ${param.localUrl})")
                }
                
                EffectNames.STICKER -> {
                    val available = VideoEffectParam.isResourceAvailable(param.localUrl)
                    settings.applySticker = available
                    Log.d("MainActivity", "贴纸效果: ${if (available) "启用" else "禁用"} (资源: ${param.localUrl})")
                }
                
                EffectNames.MUSIC -> {
                    // 音乐效果暂时不在EffectSettings中处理，但可以记录
                    val available = VideoEffectParam.isResourceAvailable(param.localUrl)
                    Log.d("MainActivity", "音乐效果: ${if (available) "可用" else "不可用"} (资源: ${param.localUrl})")
                }
                
                EffectNames.FRAME_DROP -> {
                    // 抽帧效果不需要资源文件，直接启用
                    settings.applyFrameDrop = true
                    Log.d("MainActivity", "抽帧效果: 启用")
                }
                
                EffectNames.BORDER -> {
                    val available = VideoEffectParam.isResourceAvailable(param.localUrl)
                    settings.applyBorder = available
                    Log.d("MainActivity", "边框效果: ${if (available) "启用" else "禁用"} (资源: ${param.localUrl})")
                }
                
                EffectNames.SWEEP_LIGHT -> {
                    // 扫光效果不需要资源文件，直接启用
                    settings.applySweepLight = true
                    Log.d("MainActivity", "扫光效果: 启用")
                }
                
                else -> {
                    Log.w("MainActivity", "未知的效果类型: ${param.name}")
                }
            }
        }
        
        // 设置字幕效果
        if (subtitleData != null && subtitleData.subtitles.isNotEmpty()) {
            settings.applySubtitle = true
            Log.d("MainActivity", "字幕效果: 启用 (${subtitleData.subtitles.size}条字幕)")
        }
        
        Log.d("MainActivity", "效果设置构建完成: $settings")
        return settings
    }
    
    override fun onResume() {
        super.onResume()
    }
    
    override fun onDestroy() {
        super.onDestroy()
        if (::aliAuthManager.isInitialized) {
            aliAuthManager.onDestroy()
        }
    }
}
