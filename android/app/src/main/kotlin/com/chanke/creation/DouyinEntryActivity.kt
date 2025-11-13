package com.chanke.creation

import android.app.Activity
import android.content.Intent
import android.os.Bundle
import android.util.Log

// 抖音SDK相关导包 - 使用基础API
import com.bytedance.sdk.open.aweme.CommonConstants
import com.bytedance.sdk.open.aweme.common.handler.IApiEventHandler
import com.bytedance.sdk.open.aweme.common.model.BaseReq
import com.bytedance.sdk.open.aweme.common.model.BaseResp

/**
 * 抖音SDK回调Activity
 * 用于接收从抖音APP返回的分享结果
 * 
 * 注意：这个Activity已在AndroidManifest.xml中配置
 * <activity
 *     android:name="com.chanke.creation.DouyinEntryActivity"
 *     android:exported="true"
 *     android:launchMode="singleTask" />
 */
class DouyinEntryActivity : Activity(), IApiEventHandler {
    
    companion object {
        private const val TAG = "DouyinEntryActivity"
        private var douyinPlugin: DouyinSDKPlugin? = null
        
        /**
         * 设置抖音插件实例，用于回调通信
         */
        fun setDouyinPlugin(plugin: DouyinSDKPlugin) {
            douyinPlugin = plugin
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        Log.d(TAG, "DouyinEntryActivity onCreate")
        
        try {
            // 使用基础的抖音API处理回调
            // 这里先简单处理，确保编译通过
            Log.d(TAG, "处理抖音回调 Intent: $intent")
            handleDouyinIntent(intent)
                
        } catch (e: Exception) {
            Log.e(TAG, "处理抖音回调异常", e)
            douyinPlugin?.handleDouyinCallback("error_exception")
        }
        
        // 处理完回调后关闭Activity
        finish()
    }

    override fun onNewIntent(intent: Intent?) {
        super.onNewIntent(intent)
        Log.d(TAG, "DouyinEntryActivity onNewIntent")
        setIntent(intent)
        
        // 重新处理Intent
        try {
            handleDouyinIntent(intent)
        } catch (e: Exception) {
            Log.e(TAG, "处理新Intent异常", e)
            douyinPlugin?.handleDouyinCallback("error_new_intent")
        }
    }
    
    /**
     * 处理抖音Intent的基础方法
     */
    private fun handleDouyinIntent(intent: Intent?) {
        if (intent == null) {
            douyinPlugin?.handleDouyinCallback("error_null_intent")
            return
        }
        
        // 基础的Intent处理逻辑
        val action = intent.action
        val data = intent.data
        
        Log.d(TAG, "Intent Action: $action, Data: $data")
        
        // 根据Intent内容判断结果
        val result = when {
            intent.hasExtra("error_code") -> {
                val errorCode = intent.getIntExtra("error_code", -1)
                "error_$errorCode"
            }
            intent.hasExtra("cancel") -> "cancel"
            data != null -> "success"
            else -> "success"
        }
        
        douyinPlugin?.handleDouyinCallback(result)
    }
    
    /**
     * 处理抖音API请求
     */
    override fun onReq(req: BaseReq?) {
        Log.d(TAG, "抖音请求: ${req?.javaClass?.simpleName}")
        // 通常不需要处理请求
    }

    /**
     * 处理抖音API响应
     */
    override fun onResp(resp: BaseResp?) {
        Log.d(TAG, "抖音响应: ${resp?.javaClass?.simpleName}, 错误码: ${resp?.errorCode}")
        
        val result = when (resp?.errorCode) {
            0 -> "success"
            -2 -> "cancel"
            -1 -> "error_common"
            else -> "error_${resp?.errorCode}"
        }
        
        // 通过插件将结果传递给Flutter
        douyinPlugin?.handleDouyinCallback(result)
        
        // 处理完后关闭Activity
        finish()
    }
    
    /**
     * 处理错误Intent - IApiEventHandler接口要求的方法
     */
    override fun onErrorIntent(intent: Intent?) {
        Log.e(TAG, "收到错误Intent: $intent")
        douyinPlugin?.handleDouyinCallback("error_intent")
        finish()
    }
} 