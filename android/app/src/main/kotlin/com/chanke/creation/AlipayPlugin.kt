package com.chanke.creation

import android.app.Activity
import android.text.TextUtils
import android.util.Log
import com.alipay.sdk.app.PayTask
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result
import kotlinx.coroutines.*
import java.util.*

/**
 * 支付宝支付原生插件
 * 
 * 提供支付宝支付功能的Android原生实现，通过MethodChannel与Flutter通信
 * 确保iOS构建时不会包含任何支付宝SDK代码
 */
class AlipayPlugin : FlutterPlugin, MethodCallHandler, ActivityAware {
    
    companion object {
        private const val CHANNEL = "com.chanke.creation/alipay"
        private const val TAG = "AlipayPlugin"
    }
    
    private lateinit var channel: MethodChannel
    private var activity: Activity? = null
    private val coroutineScope = CoroutineScope(Dispatchers.Main + SupervisorJob())
    
    override fun onAttachedToEngine(flutterPluginBinding: FlutterPlugin.FlutterPluginBinding) {
        channel = MethodChannel(flutterPluginBinding.binaryMessenger, CHANNEL)
        channel.setMethodCallHandler(this)
        Log.d(TAG, "支付宝插件已注册")
    }
    
    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        coroutineScope.cancel()
        Log.d(TAG, "支付宝插件已注销")
    }
    
    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activity = binding.activity
        Log.d(TAG, "插件已绑定到Activity")
    }
    
    override fun onDetachedFromActivityForConfigChanges() {
        activity = null
    }
    
    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        activity = binding.activity
    }
    
    override fun onDetachedFromActivity() {
        activity = null
        Log.d(TAG, "插件已从Activity分离")
    }
    
    override fun onMethodCall(call: MethodCall, result: Result) {
        when (call.method) {
            "isAlipayInstalled" -> {
                result.success(isAlipayInstalled())
            }
            "pay" -> {
                val payInfo = call.argument<String>("payInfo")
                if (payInfo.isNullOrEmpty()) {
                    result.error("INVALID_ARGUMENT", "支付信息不能为空", null)
                    return
                }
                processAlipayPayment(payInfo, result)
            }
            else -> {
                result.notImplemented()
            }
        }
    }
    
    /**
     * 检查是否安装支付宝客户端
     */
    private fun isAlipayInstalled(): Boolean {
        return try {
            val activity = this.activity ?: return false
            val packageManager = activity.packageManager
            val packageInfo = packageManager.getPackageInfo("com.eg.android.AlipayGphone", 0)
            packageInfo != null
        } catch (e: Exception) {
            Log.w(TAG, "检查支付宝安装状态失败: ${e.message}")
            false
        }
    }
    
    /**
     * 处理支付宝支付
     */
    private fun processAlipayPayment(payInfo: String, result: Result) {
        val currentActivity = activity
        if (currentActivity == null) {
            result.error("NO_ACTIVITY", "Activity不可用", null)
            return
        }
        
        Log.d(TAG, "开始支付宝支付流程")
        
        // 在后台线程执行支付
        coroutineScope.launch(Dispatchers.IO) {
            try {
                val payTask = PayTask(currentActivity)
                val payResult = payTask.payV2(payInfo, true)
                
                Log.d(TAG, "支付宝支付结果: $payResult")
                
                // 解析支付结果
                val parsedResult = parsePayResult(payResult)
                
                // 在主线程返回结果
                withContext(Dispatchers.Main) {
                    result.success(parsedResult)
                }
                
            } catch (e: Exception) {
                Log.e(TAG, "支付宝支付异常", e)
                withContext(Dispatchers.Main) {
                    result.error("PAYMENT_ERROR", "支付过程发生异常: ${e.message}", null)
                }
            }
        }
    }
    
    /**
     * 解析支付结果
     */
    private fun parsePayResult(result: Map<String, String>): Map<String, Any> {
        val resultStatus = result["resultStatus"] ?: ""
        val memo = result["memo"] ?: ""
        val resultData = result["result"] ?: ""
        
        return mapOf(
            "resultStatus" to resultStatus,
            "memo" to memo,
            "result" to resultData,
            "success" to (resultStatus == "9000"),
            "timestamp" to System.currentTimeMillis()
        )
    }
} 