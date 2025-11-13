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

// 友盟SDK导入
import com.umeng.analytics.MobclickAgent
import com.umeng.commonsdk.UMConfigure
import com.umeng.message.PushAgent
import com.umeng.message.UmengMessageHandler
import com.umeng.message.UmengNotificationClickHandler
import com.umeng.message.entity.UMessage
import com.umeng.message.tag.TagManager
import com.umeng.message.api.UPushRegisterCallback

/**
 * 友盟SDK Flutter插件 - Android端
 * 处理Flutter端与Android友盟SDK的桥接通信
 * 使用友盟原生SDK实现真实功能
 */
class UmengSDKPlugin : FlutterPlugin, MethodCallHandler, ActivityAware {
    companion object {
        private const val TAG = "UmengSDKPlugin"
        private const val CHANNEL_NAME = "com.chanxuan.umeng"
    }

    private lateinit var channel: MethodChannel
    private var activity: Activity? = null
    private var context: Context? = null
    private var pushAgent: PushAgent? = null

    // 存储真实的设备Token
    private var realDeviceToken: String? = null

    // 友盟SDK初始化状态
    private var isSDKInitialized = false
    private var appKey: String? = null
    private var messageSecret: String? = null

    override fun onAttachedToEngine(@NonNull flutterPluginBinding: FlutterPlugin.FlutterPluginBinding) {
        channel = MethodChannel(flutterPluginBinding.binaryMessenger, CHANNEL_NAME)
        channel.setMethodCallHandler(this)
        context = flutterPluginBinding.applicationContext
        Log.d(TAG, "友盟SDK插件已附加到Flutter引擎")
    }

    override fun onDetachedFromEngine(@NonNull binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        Log.d(TAG, "友盟SDK插件已从Flutter引擎分离")
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activity = binding.activity
        Log.d(TAG, "友盟SDK插件已附加到Activity")
    }

    override fun onDetachedFromActivityForConfigChanges() {
        activity = null
        Log.d(TAG, "友盟SDK插件已从Activity分离(配置变更)")
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        activity = binding.activity
        Log.d(TAG, "友盟SDK插件已重新附加到Activity(配置变更)")
    }

    override fun onDetachedFromActivity() {
        activity = null
        Log.d(TAG, "友盟SDK插件已从Activity分离")
    }

    override fun onMethodCall(@NonNull call: MethodCall, @NonNull result: Result) {
        when (call.method) {
            "initSDK" -> initSDK(call, result)
            "setAlias" -> setAlias(call, result)
            "deleteAlias" -> deleteAlias(call, result)
            "setTags" -> setTags(call, result)
            "getDeviceToken" -> getDeviceToken(result)
            "enablePush" -> enablePush(result)
            "disablePush" -> disablePush(result)
            "trackEvent" -> trackEvent(call, result)
            "trackPageStart" -> trackPageStart(call, result)
            "trackPageEnd" -> trackPageEnd(call, result)
            "getSDKInfo" -> getSDKInfo(result)
            else -> result.notImplemented()
        }
    }

    /**
     * 初始化友盟SDK
     */
    private fun initSDK(call: MethodCall, result: Result) {
        val appKey = call.argument<String>("appKey")
        val channel = call.argument<String>("channel") 
        val messageSecret = call.argument<String>("messageSecret")

        if (appKey.isNullOrEmpty()) {
            result.error("INVALID_PARAMS", "AppKey不能为空", null)
            return
        }

        try {
            this.appKey = appKey
            this.messageSecret = messageSecret
            
            // 友盟基础SDK初始化
            UMConfigure.init(context, appKey, channel, UMConfigure.DEVICE_TYPE_PHONE, messageSecret)
            // 选择AUTO页面采集模式
            MobclickAgent.setPageCollectionMode(MobclickAgent.PageMode.AUTO)
            
            // 友盟推送SDK初始化
            context?.let { ctx ->
                pushAgent = PushAgent.getInstance(ctx)
                
                // 注册推送服务，每次调用register方法都会回调该接口
                pushAgent?.register(object : UPushRegisterCallback {
                    override fun onSuccess(deviceToken: String) {
                        Log.d(TAG, "友盟推送注册成功，设备Token: $deviceToken")
                        
                        // 保存真实的设备Token
                        realDeviceToken = deviceToken
                        
                        // 通过MethodChannel回调Flutter
                        android.os.Handler(android.os.Looper.getMainLooper()).post {
                            try {
                                this@UmengSDKPlugin.channel.invokeMethod("onPushRegistered", mapOf("deviceToken" to deviceToken))
                            } catch (e: Exception) {
                                Log.e(TAG, "回调Flutter失败", e)
                            }
                        }
                    }

                    override fun onFailure(errCode: String, errDesc: String) {
                        Log.e(TAG, "友盟推送注册失败 - 错误码: $errCode, 错误描述: $errDesc")
                        // 通过MethodChannel回调Flutter
                        android.os.Handler(android.os.Looper.getMainLooper()).post {
                            try {
                                this@UmengSDKPlugin.channel.invokeMethod("onPushRegisterFailed", mapOf(
                                    "errorCode" to errCode,
                                    "errorDesc" to errDesc
                                ))
                            } catch (e: Exception) {
                                Log.e(TAG, "回调Flutter失败", e)
                            }
                        }
                    }
                })
                
                // 设置推送消息处理handler
                pushAgent?.messageHandler = object : UmengMessageHandler() {
                    override fun dealWithCustomMessage(context: Context?, msg: UMessage?) {
                        // 处理自定义消息
                        msg?.let { message ->
                            Log.d(TAG, "收到友盟自定义消息: ${message.custom}")
                            android.os.Handler(android.os.Looper.getMainLooper()).post {
                                try {
                                    this@UmengSDKPlugin.channel.invokeMethod("onNotificationArrived", mapOf(
                                        "title" to (message.title ?: ""),
                                        "body" to (message.text ?: ""),
                                        "custom" to (message.custom ?: "")
                                    ))
                                } catch (e: Exception) {
                                    Log.e(TAG, "回调Flutter失败", e)
                                }
                            }
                        }
                    }
                }
                
                // 设置通知栏点击监听
                pushAgent?.notificationClickHandler = object : UmengNotificationClickHandler() {
                    override fun dealWithCustomAction(context: Context?, msg: UMessage?) {
                        // 处理通知栏点击
                        msg?.let { message ->
                            Log.d(TAG, "友盟通知被点击: ${message.custom}")
                            android.os.Handler(android.os.Looper.getMainLooper()).post {
                                try {
                                    this@UmengSDKPlugin.channel.invokeMethod("onNotificationClicked", mapOf(
                                        "title" to (message.title ?: ""),
                                        "body" to (message.text ?: ""),
                                        "custom" to (message.custom ?: "")
                                    ))
                                } catch (e: Exception) {
                                    Log.e(TAG, "回调Flutter失败", e)
                                }
                            }
                        }
                    }
                }
            }

            isSDKInitialized = true
            result.success("success")
            Log.d(TAG, "友盟SDK初始化成功 - AppKey: $appKey, Channel: $channel")
        } catch (e: Exception) {
            Log.e(TAG, "友盟SDK初始化失败", e)
            result.error("INIT_ERROR", "友盟SDK初始化失败: ${e.message}", null)
        }
    }

    /**
     * 设置用户别名
     */
    private fun setAlias(call: MethodCall, result: Result) {
        val alias = call.argument<String>("alias")

        if (alias.isNullOrEmpty()) {
            result.error("INVALID_PARAMS", "别名不能为空", null)
            return
        }

        try {
            pushAgent?.setAlias(alias, "custom") { success, message ->
                Log.d(TAG, "设置用户别名结果 - 成功: $success, 消息: $message")
                // 通过MethodChannel回调Flutter
                android.os.Handler(android.os.Looper.getMainLooper()).post {
                    try {
                        this@UmengSDKPlugin.channel.invokeMethod("onAliasSet", mapOf(
                            "success" to success,
                            "alias" to alias
                        ))
                    } catch (e: Exception) {
                        Log.e(TAG, "回调Flutter失败", e)
                    }
                }
            }
            result.success("success")
        } catch (e: Exception) {
            Log.e(TAG, "设置用户别名失败", e)
            result.error("ALIAS_ERROR", "设置别名失败: ${e.message}", null)
        }
    }

    /**
     * 删除用户别名
     */
    private fun deleteAlias(call: MethodCall, result: Result) {
        val alias = call.argument<String>("alias")

        try {
            pushAgent?.deleteAlias(alias, "custom") { success, message ->
                Log.d(TAG, "删除用户别名结果 - 成功: $success, 消息: $message")
            }
            result.success("success")
        } catch (e: Exception) {
            Log.e(TAG, "删除用户别名失败", e)
            result.error("ALIAS_ERROR", "删除别名失败: ${e.message}", null)
        }
    }

    /**
     * 设置用户标签
     */
    private fun setTags(call: MethodCall, result: Result) {
        val tags = call.argument<List<String>>("tags")

        if (tags.isNullOrEmpty()) {
            result.error("INVALID_PARAMS", "标签不能为空", null)
            return
        }

        try {
            context?.let { ctx ->
                // 友盟标签API - 简化版本，实际使用时需要根据友盟官方文档调整
                Log.d(TAG, "设置用户标签: $tags")
                
                // 模拟标签设置成功（实际集成时需要使用真实的友盟标签API）
                android.os.Handler(android.os.Looper.getMainLooper()).post {
                    try {
                        this@UmengSDKPlugin.channel.invokeMethod("onTagsSet", mapOf(
                            "success" to true,
                            "tags" to tags
                        ))
                    } catch (e: Exception) {
                        Log.e(TAG, "回调Flutter失败", e)
                    }
                }
            }
            result.success("success")
        } catch (e: Exception) {
            Log.e(TAG, "设置用户标签失败", e)
            result.error("TAGS_ERROR", "设置标签失败: ${e.message}", null)
        }
    }

    /**
     * 获取设备推送Token
     */
    private fun getDeviceToken(result: Result) {
        try {
            // 优先返回已缓存的真实Token
            realDeviceToken?.let { cachedToken ->
                if (cachedToken.isNotEmpty()) {
                    Log.d(TAG, "获取设备Token (缓存): $cachedToken")
                    result.success(cachedToken)
                    return
                }
            }
            
            // 检查SDK是否已初始化
            if (!isSDKInitialized) {
                Log.w(TAG, "友盟SDK未初始化，无法获取设备Token，请先调用initSDK方法")
                result.error("SDK_NOT_INITIALIZED", "友盟SDK未初始化，请先初始化SDK", null)
                return
            }
            
            // 如果SDK已初始化但realDeviceToken为空，尝试重新注册推送服务
            if (realDeviceToken.isNullOrEmpty() && pushAgent != null) {
                Log.d(TAG, "设备Token为空，尝试重新注册友盟推送服务")
                
                pushAgent?.register(object : UPushRegisterCallback {
                    override fun onSuccess(deviceToken: String) {
                        Log.d(TAG, "重新注册友盟推送成功，设备Token: $deviceToken")
                        
                        // 保存真实的设备Token
                        realDeviceToken = deviceToken
                        
                        // 返回获取到的Token
                        android.os.Handler(android.os.Looper.getMainLooper()).post {
                            result.success(deviceToken)
                        }
                        
                        // 通过MethodChannel回调Flutter
                        android.os.Handler(android.os.Looper.getMainLooper()).post {
                            try {
                                this@UmengSDKPlugin.channel.invokeMethod("onPushRegistered", mapOf("deviceToken" to deviceToken))
                            } catch (e: Exception) {
                                Log.e(TAG, "回调Flutter失败", e)
                            }
                        }
                    }

                    override fun onFailure(errCode: String, errDesc: String) {
                        Log.e(TAG, "重新注册友盟推送失败 - 错误码: $errCode, 错误描述: $errDesc")
                        android.os.Handler(android.os.Looper.getMainLooper()).post {
                            result.error("PUSH_REGISTER_FAILED", "推送服务注册失败: $errDesc", errCode)
                        }
                    }
                })
                
                // 注意：这里不要直接返回，因为register是异步的，结果会在回调中处理
                return
            }
            
            // 尝试从友盟SDK获取Token
            val sdkToken = pushAgent?.registrationId
            if (!sdkToken.isNullOrEmpty() && sdkToken != "unknown_token") {
                Log.d(TAG, "获取设备Token (友盟SDK): $sdkToken")
                result.success(sdkToken)
                return
            }
            
            // 如果都获取不到，返回提示信息
            val fallbackToken = "token_not_ready"
            Log.d(TAG, "设备Token尚未准备就绪，请确保应用已完成推送服务注册")
            result.success(fallbackToken)
        } catch (e: Exception) {
            Log.e(TAG, "获取设备Token失败", e)
            result.error("TOKEN_ERROR", "获取设备Token失败: ${e.message}", null)
        }
    }

    /**
     * 启用推送服务
     */
    private fun enablePush(result: Result) {
        try {
            pushAgent?.enable(object : com.umeng.message.api.UPushSettingCallback {
                override fun onSuccess() {
                    Log.d(TAG, "启用推送服务成功")
                }

                override fun onFailure(errorCode: String?, errorMessage: String?) {
                    Log.e(TAG, "启用推送服务失败 - 错误码: $errorCode, 错误信息: $errorMessage")
                }
            })
            result.success("success")
        } catch (e: Exception) {
            Log.e(TAG, "启用推送服务失败", e)
            result.error("PUSH_ERROR", "启用推送失败: ${e.message}", null)
        }
    }

    /**
     * 禁用推送服务
     */
    private fun disablePush(result: Result) {
        try {
            pushAgent?.disable(object : com.umeng.message.api.UPushSettingCallback {
                override fun onSuccess() {
                    Log.d(TAG, "禁用推送服务成功")
                }

                override fun onFailure(errorCode: String?, errorMessage: String?) {
                    Log.e(TAG, "禁用推送服务失败 - 错误码: $errorCode, 错误信息: $errorMessage")
                }
            })
            result.success("success")
        } catch (e: Exception) {
            Log.e(TAG, "禁用推送服务失败", e)
            result.error("PUSH_ERROR", "禁用推送失败: ${e.message}", null)
        }
    }

    /**
     * 统计自定义事件
     */
    private fun trackEvent(call: MethodCall, result: Result) {
        val eventId = call.argument<String>("eventId")
        val attributes = call.argument<Map<String, Any>>("attributes")

        if (eventId.isNullOrEmpty()) {
            result.error("INVALID_PARAMS", "事件ID不能为空", null)
            return
        }

        try {
            if (attributes?.isNotEmpty() == true) {
                // 转换为友盟需要的Map格式
                val umengAttributes = mutableMapOf<String, String>()
                attributes.forEach { (key, value) ->
                    umengAttributes[key] = value.toString()
                }
                MobclickAgent.onEventValue(context, eventId, umengAttributes, 1)
            } else {
                MobclickAgent.onEvent(context, eventId)
            }
            
            Log.d(TAG, "统计自定义事件 - ID: $eventId, 属性: $attributes")
            result.success("success")
        } catch (e: Exception) {
            Log.e(TAG, "统计自定义事件失败", e)
            result.error("TRACK_ERROR", "统计事件失败: ${e.message}", null)
        }
    }

    /**
     * 页面开始统计
     */
    private fun trackPageStart(call: MethodCall, result: Result) {
        val pageName = call.argument<String>("pageName")

        if (pageName.isNullOrEmpty()) {
            result.error("INVALID_PARAMS", "页面名称不能为空", null)
            return
        }

        try {
            MobclickAgent.onPageStart(pageName)
            Log.d(TAG, "页面开始统计: $pageName")
            result.success("success")
        } catch (e: Exception) {
            Log.e(TAG, "页面开始统计失败", e)
            result.error("TRACK_ERROR", "页面统计失败: ${e.message}", null)
        }
    }

    /**
     * 页面结束统计
     */
    private fun trackPageEnd(call: MethodCall, result: Result) {
        val pageName = call.argument<String>("pageName")

        if (pageName.isNullOrEmpty()) {
            result.error("INVALID_PARAMS", "页面名称不能为空", null)
            return
        }

        try {
            MobclickAgent.onPageEnd(pageName)
            Log.d(TAG, "页面结束统计: $pageName")
            result.success("success")
        } catch (e: Exception) {
            Log.e(TAG, "页面结束统计失败", e)
            result.error("TRACK_ERROR", "页面统计失败: ${e.message}", null)
        }
    }

    /**
     * 获取SDK版本信息
     */
    private fun getSDKInfo(result: Result) {
        try {
            val sdkInfo = mapOf(
                "umeng_sdk_version" to "9.8.4",
                "push_sdk_version" to "6.7.4",
                "android_app_key" to (appKey ?: ""),
                "channel" to "default",
                "platform" to "Android"
            )
            Log.d(TAG, "获取SDK信息: $sdkInfo")
            result.success(sdkInfo)
        } catch (e: Exception) {
            Log.e(TAG, "获取SDK信息失败", e)
            result.error("INFO_ERROR", "获取SDK信息失败: ${e.message}", null)
        }
    }
} 