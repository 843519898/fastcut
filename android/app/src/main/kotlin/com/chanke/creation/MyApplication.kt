package com.chanke.creation

import io.flutter.app.FlutterApplication
import android.util.Log
import com.umeng.commonsdk.UMConfigure
import com.umeng.analytics.MobclickAgent

/**
 * 自定义Application类
 * 用于友盟SDK的预初始化和其他全局配置
 */
class MyApplication : FlutterApplication() {
    
    companion object {
        private const val TAG = "MyApplication"
        
        // 友盟配置参数
        private const val UMENG_APP_KEY = "6852742279267e02108a70da"
        private const val UMENG_MESSAGE_SECRET = "997e72c4540e6785f9fe235d673bc14c"
        private const val UMENG_CHANNEL = "default"
    }
    
    override fun onCreate() {
        super.onCreate()
        
        Log.d(TAG, "Application启动，开始初始化第三方SDK...")
        
        // 友盟SDK预初始化
        initUmengSDK()
        
        Log.d(TAG, "Application初始化完成")
    }
    
    /**
     * 初始化友盟SDK
     * 注意：这里是预初始化，真正的初始化在用户同意隐私政策后进行
     */
    private fun initUmengSDK() {
        try {
            Log.d(TAG, "开始初始化友盟SDK...")
            
            // 设置组件化的Log开关
            // 参数：boolean 默认为false，如需查看LOG设置为true
            UMConfigure.setLogEnabled(true) // 开发阶段开启日志，生产环境可设置为false
            
            // 友盟预初始化
            // 注意：这里暂时不调用UMConfigure.init，等用户同意隐私政策后再初始化
            // 这样可以符合隐私合规要求
            
            // 设置SessionContinueMillis
            MobclickAgent.setSessionContinueMillis(30000)
            
            Log.d(TAG, "友盟SDK预初始化完成")
        } catch (e: Exception) {
            Log.e(TAG, "友盟SDK预初始化失败", e)
        }
    }
} 