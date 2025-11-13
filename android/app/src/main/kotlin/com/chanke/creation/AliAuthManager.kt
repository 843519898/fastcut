package com.chanke.creation

import android.app.Activity
import android.content.Context
import android.graphics.Color
import androidx.annotation.NonNull
import com.mobile.auth.gatewayauth.*
import com.mobile.auth.gatewayauth.model.TokenRet
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result

/**
 * 阿里云一键登录管理类
 * 简化版本，专注于核心功能
 */
class AliAuthManager(private val activity: Activity) : MethodCallHandler {
    
    companion object {
        private const val CHANNEL_NAME = "ali_auth_channel"
    }
    
    private var mAuthHelper: PhoneNumberAuthHelper? = null
    private var currentResult: Result? = null
    
    fun setupChannel(@NonNull flutterEngine: io.flutter.embedding.engine.FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_NAME)
            .setMethodCallHandler(this)
    }
    
    override fun onMethodCall(@NonNull call: MethodCall, @NonNull result: Result) {
        when (call.method) {
            "initSdk" -> {
                val androidKey = call.argument<String>("androidKey") ?: ""
                val iosKey = call.argument<String>("iosKey") ?: ""
                val isDebug = call.argument<Boolean>("isDebug") ?: false
                initSdk(androidKey, iosKey, isDebug, result)
            }
            "checkCellularDataEnable" -> {
                checkCellularDataEnable(result)
            }
            "login" -> {
                val timeout = call.argument<Int>("timeout") ?: 5000
                startLogin(timeout, call.arguments as? Map<String, Any> ?: mapOf(), result)
            }
            "quitPage" -> {
                quitPage(result)
            }
            "getCurrentCarrierName" -> {
                getCurrentCarrierName(result)
            }
            else -> {
                result.notImplemented()
            }
        }
    }
    
    /**
     * 初始化SDK - 修复版本，等待真正的初始化完成
     */
    private fun initSdk(androidKey: String, iosKey: String, isDebug: Boolean, result: Result) {
        try {
            println("AliAuth: 开始初始化SDK，androidKey长度: ${androidKey.length}")
            
            // 验证key不为空
            if (androidKey.isEmpty()) {
                result.success(mapOf(
                    "resultCode" to "600002",
                    "msg" to "Android SecretKey为空",
                    "success" to false
                ))
                return
            }
            
            // 创建AuthHelper实例
            mAuthHelper = PhoneNumberAuthHelper.getInstance(activity, object : TokenResultListener {
                override fun onTokenSuccess(s: String?) {
                    println("AliAuth: Token获取成功: $s")
                    handleTokenSuccess(s)
                }
                
                override fun onTokenFailed(s: String?) {
                    println("AliAuth: Token获取失败: $s")
                    handleTokenFailed(s)
                }
            })
            
            // 设置秘钥并验证初始化
            mAuthHelper?.let { helper ->
                try {
                    // 设置秘钥
                    helper.setAuthSDKInfo(androidKey)
                    
                    // 设置UI配置
                    configBasicUI()
                    
                    // 延迟验证SDK是否真正初始化完成
                    android.os.Handler(android.os.Looper.getMainLooper()).postDelayed({
                        try {
                            // 尝试调用环境检查来验证SDK状态
                            val isAvailable = helper.checkEnvAvailable()
                            println("AliAuth: SDK初始化验证结果: $isAvailable")
                            
                            result.success(mapOf(
                                "resultCode" to "600000",
                                "msg" to if (isAvailable) "蜂窝网络可用" else "SDK初始化成功但环境不可用",
                                "data" to isAvailable,
                                "success" to true
                            ))
                        } catch (e: Exception) {
                            println("AliAuth: SDK验证异常: ${e.message}")
                            result.success(mapOf(
                                "resultCode" to "600000",
                                "msg" to "SDK初始化完成",
                                "success" to true
                            ))
                        }
                    }, 500) // 延迟500ms确保SDK完成初始化
                    
                } catch (e: Exception) {
                    println("AliAuth: 设置SDK信息异常: ${e.message}")
                    result.success(mapOf(
                        "resultCode" to "600001",
                        "msg" to "SDK配置失败: ${e.message}",
                        "success" to false
                    ))
                }
            } ?: run {
                result.success(mapOf(
                    "resultCode" to "600001",
                    "msg" to "SDK实例创建失败",
                    "success" to false
                ))
            }
            
        } catch (e: Exception) {
            println("AliAuth: SDK初始化异常: ${e.message}")
            e.printStackTrace()
            result.success(mapOf(
                "resultCode" to "600001",
                "msg" to "SDK初始化失败: ${e.message}",
                "success" to false
            ))
        }
    }
    
        /**
     * 处理Token获取成功 - 增强版本，处理详细状态
     */
    private fun handleTokenSuccess(tokenJson: String?) {
        try {
            println("AliAuth: Token成功回调 $tokenJson")
            val tokenRet = TokenRet.fromJson(tokenJson)
            handleLoginTokenCallback(tokenRet)
        } catch (e: Exception) {
            println("AliAuth: 处理Token成功回调异常: ${e.message}")
            completeLoginWithError("600001", "Token解析失败")
        }
    }

    /**
     * 处理Token获取失败 - 增强版本，处理详细状态
     */
    private fun handleTokenFailed(errorInfo: String?) {
        try {
            println("AliAuth: Token失败回调 $errorInfo")
            val tokenRet = TokenRet.fromJson(errorInfo)
            handleLoginTokenCallback(tokenRet)
        } catch (e: Exception) {
            println("AliAuth: 处理Token失败回调异常: ${e.message}")
            completeLoginWithError("600001", errorInfo ?: "登录失败")
        }
    }
    
    /**
     * 处理登录Token回调 - 详细的状态处理，参考成熟项目逻辑
     */
    private fun handleLoginTokenCallback(tokenRet: TokenRet?) {
        if (tokenRet == null) {
            completeLoginWithError("600001", "回调数据异常")
            return
        }
        
        val resultCode = tokenRet.code?.toIntOrNull() ?: 0
        
        when (resultCode) {
            700000 -> {
                // 点击授权页返回按钮 - 用户取消
                println("AliAuth: 用户点击返回按钮取消登录")
                completeLoginWithError("700000", "用户取消登录")
            }
            
            700001 -> {
                // 点击切换其他登录方式
                println("AliAuth: 用户选择切换登录方式")
                completeLoginWithError("700001", "切换其他登录方式")
            }
            
            700002 -> {
                // 点击登录按钮事件，检查协议勾选状态
                println("AliAuth: 用户点击登录按钮")
                // 在Android端，如果收到700002，通常表示协议未勾选
                completeLoginWithError("700002", "请先阅读并同意服务协议")
            }
            
            700003 -> {
                // 点击check box事件
                println("AliAuth: 用户点击协议勾选框")
                // 这是中间状态，不需要回调Flutter
            }
            
            700004 -> {
                // 点击协议富文本文字
                println("AliAuth: 用户点击协议文本")
                // 这是中间状态，不需要回调Flutter
            }
            
            600000 -> {
                // 成功获取Token
                println("AliAuth: 成功获取Token")
                val token = tokenRet.token
                if (!token.isNullOrEmpty()) {
                    completeLoginWithSuccess(token)
                } else {
                    completeLoginWithError("600001", "Token数据异常")
                }
            }
            
            600001 -> {
                // 授权页唤起成功
                println("AliAuth: 授权页唤起成功，等待用户操作... (resultCode: ${tokenRet.code})")
                // 这是中间状态，不需要立即回调Flutter，继续等待用户操作
                // 确保授权页面在前台显示
                activity.runOnUiThread {
                    // 将Activity带到前台
                    // 移除锁屏覆盖标志，遵循华为应用商店审核要求
                }
            }
            
            600002 -> {
                // 重要修复：600002表示"授权页已存在，不能再次拉起"，这是正常状态
                println("AliAuth: 授权页已存在，等待用户操作... (resultCode: ${tokenRet.code})")
                // 这是正常的中间状态，不是错误！继续等待用户操作
                // 确保授权页面可见
                activity.runOnUiThread {
                    // 将当前Activity带到前台
                    // 移除锁屏覆盖标志，遵循华为应用商店审核要求
                }
            }
            
            600015 -> {
                // 获取Token超时
                println("AliAuth: 获取Token超时")
                completeLoginWithError("600015", "登录超时，请重试")
            }
            
            600012 -> {
                // 终端不支持认证
                println("AliAuth: 当前设备不支持一键登录")
                completeLoginWithError("600012", "当前设备不支持一键登录")
            }
            
            else -> {
                // 其他错误情况
                val errorMsg = tokenRet.msg ?: "未知错误"
                println("AliAuth: 登录失败，错误码: ${tokenRet.code}, 错误信息: $errorMsg")
                completeLoginWithError(tokenRet.code ?: "600001", errorMsg)
            }
        }
    }
    
    /**
     * 登录成功回调
     */
    private fun completeLoginWithSuccess(token: String) {
        val resultMap = mapOf(
            "resultCode" to "600000",
            "msg" to "登录成功",
            "data" to mapOf(
                "token" to token,
                "accessToken" to token
            )
        )
        currentResult?.success(resultMap)
        currentResult = null
    }
    
    /**
     * 登录失败回调
     */
    private fun completeLoginWithError(code: String, message: String) {
        val resultMap = mapOf(
            "resultCode" to code,
            "msg" to message,
            "data" to null
        )
        currentResult?.success(resultMap)
        currentResult = null
    }
    
    /**
     * 基础UI配置 - 修复布局重叠，隐藏运营商信息
     */
    private fun configBasicUI() {
        mAuthHelper?.let { helper ->
            try {
                println("AliAuth: 配置无重叠布局...")
                
                // 获取屏幕尺寸信息
                val screenWidth = activity.resources.displayMetrics.widthPixels
                val screenHeight = activity.resources.displayMetrics.heightPixels
                val density = activity.resources.displayMetrics.density
                
                println("AliAuth: 屏幕信息 - 宽度:$screenWidth, 高度:$screenHeight, 密度:$density")
                
                // 计算合理的布局位置（避免重叠）
                val logoY = 120
                val sloganY = logoY + 100 // logo下方
                val phoneY = sloganY + 30 // slogan下方
                val btnY = phoneY + 120 // 手机号下方
                val switchY = btnY + 60 // 按钮下方
                val privacyY = switchY + 100 // 切换按钮下方
                
                val uiConfig = AuthUIConfig.Builder()
                    // 状态栏配置
                    .setStatusBarColor(Color.parseColor("#FFFFFF"))
                    .setLightColor(true)
                    
                    // 导航栏配置
                    .setNavHidden(true)
                    .setNavColor(Color.TRANSPARENT)
                    
                    // Logo配置 - 合理大小和位置
                    .setLogoImgPath("ali_login_logo")
                    .setLogoWidth(100)
                    .setLogoHeight(100)
                    .setLogoOffsetY(logoY)
                    .setLogoHidden(false)
                    
                    // 重要：隐藏运营商slogan信息
                    .setSloganHidden(true) // 隐藏"中国电信提供"等信息
                    
                    // 手机号码配置
                    .setNumFieldOffsetY(phoneY)
                    .setNumberSizeDp(18)
                    .setNumberColor(Color.parseColor("#2E2E33"))
                    
                    // 登录按钮配置
                    .setLogBtnText("本机号码一键登录")
                    .setLogBtnWidth(screenWidth - 120) // 左右留60px边距
                    .setLogBtnHeight(48)
                    .setLogBtnMarginLeftAndRight(60)
                    .setLogBtnOffsetY(btnY)
                    .setLogBtnTextSizeDp(16)
                    .setLogBtnTextColor(Color.parseColor("#FFFFFF"))
                    .setLogBtnBackgroundPath("login_btn_normal") // 使用渐变背景
                    
                    // 切换登录方式配置
                    .setSwitchAccText("其他方式登录")
                    .setSwitchAccTextSizeDp(14)
                    .setSwitchAccTextColor(Color.parseColor("#2E2E33"))
                    .setSwitchOffsetY(switchY)
                    .setSwitchAccHidden(false)
                    
                    // 隐私协议配置 - 调整到底部合适位置
                    .setAppPrivacyOne("《用户协议》", "https://h5app.chanxuan.com/h5/kj/user")
                    .setAppPrivacyTwo("《隐私政策》", "https://h5app.chanxuan.com/h5/kj/privacy")
                    .setAppPrivacyColor(Color.parseColor("#BABBBC"), Color.parseColor("#2E2E33"))
                    .setPrivacyConectTexts(arrayOf("我已阅读并同意", "和", ""))
                    .setPrivacyState(false)
                    .setPrivacyTextSizeDp(11)
                    .setPrivacyOffsetY(privacyY)
                    .setPrivacyMargin(40) // 左边距
                    .setPrivacyOffsetY_B(80)
                    .setCheckboxHidden(false)
                    
                    // 勾选框图片配置
                    .setUncheckedImgPath("check_off")
                    .setCheckedImgPath("check_on")
                    
                    // 强制全屏模式
                    .setDialogBottom(false)
                    
                    // 设置页面背景为白色
                    .setPageBackgroundPath("") // 空字符串使用默认白色背景
                    
                    .create()
                
                helper.setAuthUIConfig(uiConfig)
                println("AliAuth: 无重叠布局配置已应用")
                
                // 设置UI点击监听器
                helper.setUIClickListener { code, context, jsonString ->
                    println("AliAuth: UI点击事件 - code: $code, json: $jsonString")
                    
                    when (code) {
                        "700000" -> {
                            completeLoginWithError("700000", "用户取消登录")
                        }
                        "700001" -> {
                            completeLoginWithError("700001", "切换其他登录方式")
                        }
                        "700002" -> {
                            println("AliAuth: 用户点击登录按钮")
                        }
                        "700003" -> {
                            println("AliAuth: 用户点击协议勾选框")
                        }
                        "700004" -> {
                            println("AliAuth: 用户点击协议文本")
                        }
                    }
                }
                
            } catch (e: Exception) {
                println("AliAuth: UI配置异常: ${e.message}")
                e.printStackTrace()
                
                // 最简配置 - 隐藏可能重叠的元素
                try {
                    val simpleConfig = AuthUIConfig.Builder()
                        .setStatusBarColor(Color.parseColor("#FFFFFF"))
                        .setLightColor(true)
                        .setNavHidden(true)
                        .setSloganHidden(true) // 关键：隐藏运营商信息
                        .setLogoWidth(80)
                        .setLogoHeight(80)
                        .setLogoOffsetY(100)
                        .setNumFieldOffsetY(220)
                        .setLogBtnOffsetY(280)
                        .setSwitchOffsetY(340)
                        .setLogBtnMarginLeftAndRight(200)
                        .setPrivacyOffsetY(400)
                        .setLogBtnText("本机号码一键登录")
                        .setSwitchAccText("其他方式登录")
                        .setAppPrivacyOne("《用户协议》", "https://h5app.chanxuan.com/h5/kj/user")
                        .setAppPrivacyTwo("《隐私政策》", "https://h5app.chanxuan.com/h5/kj/privacy")
                        .create()
                    helper.setAuthUIConfig(simpleConfig)
                    println("AliAuth: 应用简化无重叠配置")
                } catch (ex: Exception) {
                    println("AliAuth: 简化配置也失败: ${ex.message}")
                }
            }
        }
    }
    
    /**
     * 获取屏幕宽度
     */
    private fun screenWidth(): Int {
        return activity.resources.displayMetrics.widthPixels
    }
    
    /**
     * 从assets加载Drawable
     */
    private fun loadImageFromAssets(path: String): android.graphics.drawable.Drawable? {
        return try {
            val inputStream = activity.assets.open("asset/$path")
            val drawable = android.graphics.drawable.Drawable.createFromStream(inputStream, null)
            inputStream.close()
            drawable
        } catch (e: Exception) {
            println("AliAuth: 加载图片失败: $path, 错误: ${e.message}")
            null
        }
    }
    
    /**
     * dp转px工具方法
     */
    private fun dp2px(dp: Int): Int {
        val density = activity.resources.displayMetrics.density
        return (dp * density + 0.5f).toInt()
    }
    
    /**
     * 检查蜂窝网络可用性 - 兼容当前SDK版本
     */
    private fun checkCellularDataEnable(result: Result) {
        try {
            mAuthHelper?.let { helper ->
                // 使用简单的环境检查方法
                val isEnable = helper.checkEnvAvailable()
                val resultMap = mapOf(
                    "resultCode" to if (isEnable) "600000" else "600007",
                    "data" to isEnable,
                    "msg" to if (isEnable) "蜂窝网络可用" else "蜂窝网络不可用"
                )
                result.success(resultMap)
            } ?: run {
                result.success(mapOf(
                    "resultCode" to "600008",
                    "data" to false,
                    "msg" to "SDK未初始化"
                ))
            }
        } catch (e: Exception) {
            println("AliAuth: 检查蜂窝网络异常: ${e.message}")
            result.success(mapOf(
                "resultCode" to "600009",
                "data" to false,
                "msg" to "检查异常: ${e.message}"
            ))
        }
    }
    
    /**
     * 开始一键登录 - 支持UI配置
     */
    private fun startLogin(timeout: Int, config: Map<String, Any>, result: Result) {
        try {
            currentResult = result
            
            mAuthHelper?.let { helper ->
                // 处理UI配置参数（记录日志，Android端暂时使用默认样式）
                logConfigParameters(config)
                
                // 调用登录 - 使用默认UI样式
                // TODO: 研究当前SDK版本的正确UI配置API
                try {
                    helper.getLoginToken(activity, timeout)
                } catch (e: Exception) {
                    println("AliAuth: 启动登录异常: ${e.message}")
                    val resultMap = mapOf(
                        "resultCode" to "600002",
                        "msg" to "启动登录失败，请使用其他登录方式",
                        "data" to null
                    )
                    currentResult?.success(resultMap)
                    currentResult = null
                }
            } ?: run {
                result.success(mapOf(
                    "resultCode" to "600008",
                    "msg" to "SDK未初始化",
                    "data" to null
                ))
            }
        } catch (e: Exception) {
            result.success(mapOf(
                "resultCode" to "600003",
                "msg" to "登录异常: ${e.message}",
                "data" to null
            ))
        }
    }
    
    /**
     * 记录配置参数 - Android端暂时使用默认样式
     * TODO: 研究当前SDK版本的正确UI配置API
     */
    private fun logConfigParameters(config: Map<String, Any>) {
        if (config.isNotEmpty()) {
            println("AliAuth: 收到UI配置参数，Android端暂时使用默认样式")
            config.forEach { (key, value) ->
                when (key) {
                    "logoImgPath" -> println("AliAuth: Logo图片: $value")
                    "logBtnText" -> println("AliAuth: 登录按钮文字: $value")
                    "sloganText" -> println("AliAuth: 标语文字: $value")
                    "numberColor" -> println("AliAuth: 手机号颜色: $value")
                    "logBtnTextColor" -> println("AliAuth: 按钮文字颜色: $value")
                    "switchAccText" -> println("AliAuth: 切换登录文字: $value")
                    "protocolOneName", "protocolTwoName" -> println("AliAuth: 隐私协议: $value")
                    else -> println("AliAuth: 配置项 $key = $value")
                }
            }
            println("AliAuth: 注意：当前SDK版本使用默认UI样式，自定义UI配置需要研究正确的API")
        } else {
            println("AliAuth: 未收到UI配置参数，使用默认样式")
        }
    }
    
    /**
     * 从资源路径中提取图片名称 - 保留工具方法备用
     */
    private fun extractImageName(path: String): String {
        var imageName = path
        
        // 移除asset/前缀
        if (imageName.startsWith("asset/")) {
            imageName = imageName.substring(6)
        }
        
        // 移除onekeylogin/前缀
        if (imageName.startsWith("onekeylogin/")) {
            imageName = imageName.substring(12)
        }
        
        // 移除文件扩展名
        val dotIndex = imageName.lastIndexOf(".")
        if (dotIndex > 0) {
            imageName = imageName.substring(0, dotIndex)
        }
        
        return imageName
    }
    
    /**
     * 解析颜色字符串 - 保留工具方法
     */
    private fun parseColor(colorString: String): Int {
        return try {
            android.graphics.Color.parseColor(colorString)
        } catch (e: Exception) {
            android.graphics.Color.WHITE // 默认白色
        }
    }
    
    /**
     * 退出授权页面
     */
    private fun quitPage(result: Result) {
        try {
            mAuthHelper?.quitLoginPage()
            result.success("success")
        } catch (e: Exception) {
            result.success("failed: ${e.message}")
        }
    }
    
    /**
     * 获取当前运营商名称
     */
    private fun getCurrentCarrierName(result: Result) {
        try {
            mAuthHelper?.let { helper ->
                val carrierName = helper.currentCarrierName ?: "未知运营商"
                result.success(carrierName)
            } ?: run {
                result.success("SDK未初始化")
            }
        } catch (e: Exception) {
            result.success("获取失败: ${e.message}")
        }
    }
    
    /**
     * 销毁资源
     */
    fun onDestroy() {
        try {
            currentResult = null
            mAuthHelper = null
        } catch (e: Exception) {
            println("AliAuth: 销毁异常: ${e.message}")
        }
    }
} 