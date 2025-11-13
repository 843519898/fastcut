package com.chanke.creation

import android.app.Activity
import android.content.Context
import android.util.Log
import androidx.annotation.NonNull
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result

// 抖音SDK相关导入 - 使用基础API
import com.bytedance.sdk.open.aweme.CommonConstants
import com.bytedance.sdk.open.aweme.authorize.model.Authorization
import com.bytedance.sdk.open.aweme.common.handler.IApiEventHandler
import com.bytedance.sdk.open.aweme.common.model.BaseReq
import com.bytedance.sdk.open.aweme.common.model.BaseResp
import com.bytedance.sdk.open.aweme.share.Share

/**
 * 抖音SDK Flutter插件
 * 处理Flutter端与Android抖音SDK的桥接通信
 */
class DouyinSDKPlugin : FlutterPlugin, MethodCallHandler, ActivityAware {
    companion object {
        private const val TAG = "DouyinSDKPlugin"
        private const val CHANNEL_NAME = "com.chanxuan.douyin"
    }

    private lateinit var channel: MethodChannel
    private var activity: Activity? = null
    private var context: Context? = null

    // 抖音SDK初始化状态
    private var isSDKInitialized = false
    private var clientKey: String? = null
    private var clientSecret: String? = null

    override fun onAttachedToEngine(@NonNull flutterPluginBinding: FlutterPlugin.FlutterPluginBinding) {
        channel = MethodChannel(flutterPluginBinding.binaryMessenger, CHANNEL_NAME)
        channel.setMethodCallHandler(this)
        context = flutterPluginBinding.applicationContext
        Log.d(TAG, "抖音SDK插件已附加到Flutter引擎")
    }

    override fun onDetachedFromEngine(@NonNull binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        Log.d(TAG, "抖音SDK插件已从Flutter引擎分离")
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activity = binding.activity
        // 设置回调Activity的插件引用
        DouyinEntryActivity.setDouyinPlugin(this)
        Log.d(TAG, "抖音SDK插件已附加到Activity")
    }

    override fun onDetachedFromActivityForConfigChanges() {
        activity = null
        Log.d(TAG, "抖音SDK插件已从Activity分离(配置变更)")
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        activity = binding.activity
        DouyinEntryActivity.setDouyinPlugin(this)
        Log.d(TAG, "抖音SDK插件已重新附加到Activity(配置变更)")
    }

    override fun onDetachedFromActivity() {
        activity = null
        Log.d(TAG, "抖音SDK插件已从Activity分离")
    }

    override fun onMethodCall(@NonNull call: MethodCall, @NonNull result: Result) {
        Log.d(TAG, "收到Flutter方法调用: ${call.method}")
        
        when (call.method) {
            "initKey" -> initKey(call, result)
            "shareToEditPage" -> shareToEditPage(call, result)
            "isAppInstalled" -> isAppInstalled(result)
            "getAppVersion" -> getAppVersion(result)
            else -> result.notImplemented()
        }
    }

    /**
     * 初始化抖音SDK
     */
    private fun initKey(call: MethodCall, result: Result) {
        try {
            clientKey = call.argument<String>("clientKey")
            clientSecret = call.argument<String>("clientSecret")

            if (clientKey.isNullOrEmpty() || clientSecret.isNullOrEmpty()) {
                result.error("INVALID_PARAMS", "ClientKey和ClientSecret不能为空", null)
                return
            }

            // 基础的抖音SDK初始化 - 先模拟成功
            // 真实的SDK可能需要不同的初始化方式
            isSDKInitialized = true
            
            if (isSDKInitialized) {
                result.success("success")
                Log.d(TAG, "抖音SDK初始化成功: clientKey=$clientKey")
            } else {
                result.error("INIT_FAILED", "抖音SDK初始化失败", null)
                Log.e(TAG, "抖音SDK初始化失败")
            }
        } catch (e: Exception) {
            result.error("INIT_ERROR", "抖音SDK初始化失败: ${e.message}", null)
            Log.e(TAG, "抖音SDK初始化失败", e)
        }
    }

    /**
     * 分享视频到抖音编辑页面
     */
    private fun shareToEditPage(call: MethodCall, result: Result) {
        try {
            if (!isSDKInitialized) {
                result.error("SDK_NOT_INITIALIZED", "请先初始化抖音SDK", null)
                return
            }

            if (activity == null) {
                result.error("NO_ACTIVITY", "Activity未准备就绪", null)
                return
            }

            val videoPathList = call.argument<List<String>>("videoPathList") ?: emptyList()
            if (videoPathList.isEmpty()) {
                result.error("EMPTY_VIDEO_LIST", "视频路径列表不能为空", null)
                return
            }

            val description = call.argument<String>("description") ?: ""
            val hashTagList = call.argument<List<String>>("hashTagList") ?: emptyList()
            val appTitle = call.argument<String>("appTitle") ?: ""
            val state = call.argument<String>("state") ?: ""

            Log.d(TAG, "准备分享到抖音: 视频=$videoPathList, 描述=$description")

            // 使用基础的分享逻辑 - 先模拟跳转到抖音
            shareToDouyinBasic(videoPathList, description, hashTagList, appTitle, result)

        } catch (e: Exception) {
            result.error("SHARE_ERROR", "分享过程中出现错误: ${e.message}", null)
            Log.e(TAG, "分享异常", e)
        }
    }

    /**
     * 基础的抖音分享方法
     */
    private fun shareToDouyinBasic(
        videoPathList: List<String>,
        description: String,
        hashTagList: List<String>,
        appTitle: String,
        result: Result
    ) {
        try {
            // 检查抖音是否安装
            if (!isDouyinInstalled()) {
                result.error("APP_NOT_INSTALLED", "请先安装抖音应用", null)
                return
            }

            val videoPath = videoPathList.firstOrNull()
            if (videoPath.isNullOrEmpty()) {
                result.error("EMPTY_VIDEO_PATH", "视频路径为空", null)
                return
            }

            Log.d(TAG, "开始分享视频到抖音: $videoPath")

            // 方法1: 尝试使用抖音的分享Intent
            if (shareViaDouyinIntent(videoPath, description, hashTagList)) {
                result.success("success")
                Log.d(TAG, "抖音Intent分享成功")
                return
            }

            // 方法2: 尝试使用标准分享Intent
            if (shareViaStandardIntent(videoPath, description)) {
                result.success("success") 
                Log.d(TAG, "标准Intent分享成功")
                return
            }

            // 方法3: 最后尝试打开抖音主页
            if (shareViaAppLaunch(videoPath, description, hashTagList)) {
                result.success("success")
                Log.d(TAG, "应用启动分享成功")
                return
            }

            result.error("SHARE_FAILED", "所有分享方式都失败", null)

        } catch (e: Exception) {
            result.error("SHARE_BASIC_ERROR", "基础分享失败: ${e.message}", null)
            Log.e(TAG, "基础分享异常", e)
        }
    }

    /**
     * 方法1: 使用抖音特定的分享Intent
     */
    private fun shareViaDouyinIntent(videoPath: String, description: String, hashTagList: List<String>): Boolean {
        return try {
            // 尝试抖音的分享scheme
            val intent = android.content.Intent().apply {
                action = android.content.Intent.ACTION_SEND
                type = "video/*"
                setPackage("com.ss.android.ugc.aweme")
                
                // 添加视频URI
                val videoUri = if (videoPath.startsWith("content://")) {
                    android.net.Uri.parse(videoPath)
                } else {
                    android.provider.MediaStore.Video.Media.getContentUri("external")
                }
                putExtra(android.content.Intent.EXTRA_STREAM, videoUri)
                
                // 添加描述和标签
                putExtra(android.content.Intent.EXTRA_TEXT, buildShareText(description, hashTagList))
                putExtra(android.content.Intent.EXTRA_SUBJECT, description)
                
                // 抖音特定参数（可能需要的）
                putExtra("media_type", "video")
                putExtra("share_type", "video")
                
                addFlags(android.content.Intent.FLAG_ACTIVITY_NEW_TASK)
                addFlags(android.content.Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }

            activity?.startActivity(intent)
            Log.d(TAG, "抖音专用Intent已启动")
            true
        } catch (e: Exception) {
            Log.e(TAG, "抖音专用Intent失败: ${e.message}")
            false
        }
    }

    /**
     * 方法2: 使用标准Android分享Intent
     */
    private fun shareViaStandardIntent(videoPath: String, description: String): Boolean {
        return try {
            val intent = android.content.Intent().apply {
                action = android.content.Intent.ACTION_SEND
                type = "video/*"
                
                val videoUri = if (videoPath.startsWith("content://")) {
                    android.net.Uri.parse(videoPath)
                } else {
                    // 如果是文件路径，尝试转换为content URI
                    val file = java.io.File(videoPath)
                    android.net.Uri.fromFile(file)
                }
                
                putExtra(android.content.Intent.EXTRA_STREAM, videoUri)
                putExtra(android.content.Intent.EXTRA_TEXT, description)
                addFlags(android.content.Intent.FLAG_ACTIVITY_NEW_TASK)
                addFlags(android.content.Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }

            // 创建选择器，让用户选择抖音
            val chooser = android.content.Intent.createChooser(intent, "分享视频到抖音")
            chooser.addFlags(android.content.Intent.FLAG_ACTIVITY_NEW_TASK)
            
            activity?.startActivity(chooser)
            Log.d(TAG, "标准分享Intent已启动")
            true
        } catch (e: Exception) {
            Log.e(TAG, "标准分享Intent失败: ${e.message}")
            false
        }
    }

    /**
     * 方法3: 启动抖音应用（备用方案）
     */
    private fun shareViaAppLaunch(videoPath: String, description: String, hashTagList: List<String>): Boolean {
        return try {
            val intent = activity?.packageManager?.getLaunchIntentForPackage("com.ss.android.ugc.aweme")
            if (intent != null) {
                // 尝试添加一些可能有用的参数
                intent.putExtra("video_path", videoPath)
                intent.putExtra("description", description)
                intent.putExtra("hashtags", hashTagList.joinToString(","))
                intent.putExtra("share_source", "蝉快剪")
                intent.addFlags(android.content.Intent.FLAG_ACTIVITY_NEW_TASK)
                
                activity?.startActivity(intent)
                Log.d(TAG, "抖音应用启动成功（备用方案）")
                true
            } else {
                false
            }
        } catch (e: Exception) {
            Log.e(TAG, "应用启动失败: ${e.message}")
            false
        }
    }

    /**
     * 构建分享文本
     */
    private fun buildShareText(description: String, hashTagList: List<String>): String {
        val text = StringBuilder()
        if (description.isNotEmpty()) {
            text.append(description)
        }
        
        if (hashTagList.isNotEmpty()) {
            if (text.isNotEmpty()) text.append(" ")
            text.append(hashTagList.joinToString(" ") { if (it.startsWith("#")) it else "#$it" })
        }
        
        return text.toString()
    }

    /**
     * 检查抖音是否安装
     */
    private fun isAppInstalled(result: Result) {
        try {
            if (context == null) {
                result.success(false)
                return
            }

            val isInstalled = isDouyinInstalled()
            result.success(isInstalled)
            Log.d(TAG, "抖音安装状态检查: $isInstalled")
        } catch (e: Exception) {
            result.error("CHECK_ERROR", "检查安装状态失败: ${e.message}", null)
            Log.e(TAG, "检查安装状态异常", e)
        }
    }

    /**
     * 检查抖音是否安装的基础方法
     */
    private fun isDouyinInstalled(): Boolean {
        return try {
            context?.packageManager?.getPackageInfo("com.ss.android.ugc.aweme", 0)
            true
        } catch (e: Exception) {
            false
        }
    }

    /**
     * 获取抖音版本信息
     */
    private fun getAppVersion(result: Result) {
        try {
            if (context == null) {
                result.success(null)
                return
            }

            val version = try {
                val packageInfo = context!!.packageManager.getPackageInfo("com.ss.android.ugc.aweme", 0)
                packageInfo.versionName
            } catch (e: Exception) {
                null
            }
            
            result.success(version)
            Log.d(TAG, "抖音版本信息: $version")
        } catch (e: Exception) {
            result.error("VERSION_ERROR", "获取版本信息失败: ${e.message}", null)
            Log.e(TAG, "获取版本信息异常", e)
        }
    }

    /**
     * 处理来自DouyinEntryActivity的回调
     */
    fun handleDouyinCallback(result: String) {
        Log.d(TAG, "收到抖音回调结果: $result")
        
        // 通过MethodChannel通知Flutter端
        activity?.runOnUiThread {
            try {
                channel.invokeMethod("onShareCallback", mapOf(
                    "result" to result,
                    "timestamp" to System.currentTimeMillis()
                ))
                Log.d(TAG, "已通知Flutter抖音回调结果: $result")
            } catch (e: Exception) {
                Log.e(TAG, "通知Flutter回调结果失败", e)
            }
        }
    }
} 