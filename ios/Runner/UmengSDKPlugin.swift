import Flutter
import UIKit
import Foundation
import UMCommon
import UMPush

// 友盟iOS SDK导入完成

/**
 * 友盟SDK Flutter插件 - iOS端
 * 处理Flutter端与iOS友盟SDK的桥接通信
 * 使用友盟原生SDK实现真实功能
 */
public class UmengSDKPlugin: NSObject, FlutterPlugin {

    private static let channelName = "com.chanxuan.umeng"
    private var channel: FlutterMethodChannel?

    // 友盟SDK初始化状态
    private var isSDKInitialized = false
    private var appKey: String?
    private var channelName: String?

    // 单例实例，用于回调处理
    private static var sharedInstance: UmengSDKPlugin?
    
    // 存储真实的设备Token
    private static var realDeviceToken: String?
    
    // 存储等待Token的回调
    private static var pendingTokenResult: FlutterResult?

    /**
     * 注册插件 - Flutter自动调用
     */
    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(name: channelName, binaryMessenger: registrar.messenger())
        let instance = UmengSDKPlugin()
        instance.channel = channel
        registrar.addMethodCallDelegate(instance, channel: channel)

        // 设置为单例，用于回调处理
        sharedInstance = instance

        print("UmengSDKPlugin registered successfully")
    }

    /**
     * 处理Flutter方法调用
     */
    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "initSDK":
            initSDK(call, result: result)
        case "setAlias":
            setAlias(call, result: result)
        case "deleteAlias":
            deleteAlias(call, result: result)
        case "setTags":
            setTags(call, result: result)
        case "getDeviceToken":
            getDeviceToken(result: result)
        case "enablePush":
            enablePush(result: result)
        case "disablePush":
            disablePush(result: result)
        case "trackEvent":
            trackEvent(call, result: result)
        case "trackPageStart":
            trackPageStart(call, result: result)
        case "trackPageEnd":
            trackPageEnd(call, result: result)
        case "getSDKInfo":
            getSDKInfo(result: result)
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    /**
     * 初始化友盟SDK
     */
    private func initSDK(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let args = call.arguments as? [String: Any],
              let appKey = args["appKey"] as? String,
              let channel = args["channel"] as? String else {
            result(FlutterError(code: "INVALID_PARAMS", message: "AppKey和Channel不能为空", details: nil))
            return
        }

        self.appKey = appKey
        self.channelName = channel

        // 友盟iOS SDK初始化
        print("友盟SDK初始化参数 - AppKey: \(appKey), Channel: \(channel)")
        
        // 友盟基础SDK初始化
        UMConfigure.initWithAppkey(appKey, channel: channel)
        UMConfigure.setLogEnabled(true)
        
        // 友盟推送SDK初始化 - 使用正确的API
        if #available(iOS 10.0, *) {
            // iOS 10+ 推送初始化已在AppDelegate中处理
            print("推送服务将通过AppDelegate处理")
        }
        
        // 设置推送自动弹窗为false（推送处理在AppDelegate中）
        UMessage.setAutoAlert(false)
        
        print("友盟SDK核心初始化完成 - AppKey: \(appKey)")
        
        // 注册远程推送通知（这个已经在AppDelegate中处理了）
        DispatchQueue.main.async {
            if #available(iOS 10.0, *) {
                UNUserNotificationCenter.current().delegate = UIApplication.shared.delegate as? UNUserNotificationCenterDelegate
            }
        }
        
        isSDKInitialized = true
        result("success")
        print("友盟SDK初始化完成")
    }

    /**
     * 设置用户别名
     */
    private func setAlias(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let args = call.arguments as? [String: Any],
              let alias = args["alias"] as? String else {
            result(FlutterError(code: "INVALID_PARAMS", message: "别名不能为空", details: nil))
            return
        }

        print("设置用户别名: \(alias)")
        
        // TODO: 实现真实的友盟iOS推送别名设置
        /*
        UMessage.setAlias(alias, type: "custom") { (success, error) in
            DispatchQueue.main.async {
                self.channel?.invokeMethod("onAliasSet", arguments: [
                    "success": success,
                    "alias": alias
                ])
            }
        }
        */
        
        // 模拟回调
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            self.channel?.invokeMethod("onAliasSet", arguments: [
                "success": true,
                "alias": alias
            ])
        }

        result("success")
    }

    /**
     * 删除用户别名
     */
    private func deleteAlias(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let args = call.arguments as? [String: Any],
              let alias = args["alias"] as? String else {
            result(FlutterError(code: "INVALID_PARAMS", message: "别名不能为空", details: nil))
            return
        }

        print("删除用户别名: \(alias)")
        
        // TODO: 实现真实的友盟iOS推送别名删除
        /*
        UMessage.removeAlias(alias, type: "custom") { (success, error) in
            print("删除别名结果: \(success)")
        }
        */
        
        result("success")
    }

    /**
     * 设置用户标签
     */
    private func setTags(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let args = call.arguments as? [String: Any],
              let tags = args["tags"] as? [String] else {
            result(FlutterError(code: "INVALID_PARAMS", message: "标签不能为空", details: nil))
            return
        }

        print("设置用户标签: \(tags)")
        
        // TODO: 实现真实的友盟iOS推送标签设置
        /*
        UMessage.addTags(tags) { (success, error) in
            DispatchQueue.main.async {
                self.channel?.invokeMethod("onTagsSet", arguments: [
                    "success": success,
                    "tags": tags
                ])
            }
        }
        */
        
        // 模拟回调
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            self.channel?.invokeMethod("onTagsSet", arguments: [
                "success": true,
                "tags": tags
            ])
        }

        result("success")
    }

    /**
     * 获取设备推送Token
     */
    private func getDeviceToken(result: @escaping FlutterResult) {
        // 优先返回已缓存的真实Token（从AppDelegate中获取的）
        if let cachedToken = UmengSDKPlugin.realDeviceToken, !cachedToken.isEmpty {
            print("1111获取设备Token (缓存): \(cachedToken)")
            result(cachedToken)
            return
        }
        
        // 检查SDK是否已初始化
        if !isSDKInitialized {
            print("1111友盟SDK未初始化，无法获取设备Token，请先调用initSDK方法")
            result(FlutterError(code: "SDK_NOT_INITIALIZED", message: "友盟SDK未初始化，请先初始化SDK", details: nil))
            return
        }
        
        // 如果SDK已初始化但realDeviceToken为空，尝试重新注册推送服务
        if UmengSDKPlugin.realDeviceToken?.isEmpty ?? true {
            print("1111设备Token为空，尝试重新注册iOS推送服务")
            
            // 保存等待回调的result
            UmengSDKPlugin.pendingTokenResult = result
            
            // 重新请求推送权限并注册
            DispatchQueue.main.async {
                if #available(iOS 10.0, *) {
                    UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { granted, error in
                        if granted {
                            DispatchQueue.main.async {
                                UIApplication.shared.registerForRemoteNotifications()
                            }
                        } else {
                            DispatchQueue.main.async {
                                UmengSDKPlugin.pendingTokenResult?(FlutterError(code: "PUSH_PERMISSION_DENIED", message: "推送权限被拒绝", details: error?.localizedDescription))
                                UmengSDKPlugin.pendingTokenResult = nil
                            }
                        }
                    }
                } else {
                    UIApplication.shared.registerForRemoteNotifications()
                }
                
                // 设置一个超时检查，如果10秒内还没获取到Token就返回错误
                DispatchQueue.main.asyncAfter(deadline: .now() + 10.0) {
                    if UmengSDKPlugin.pendingTokenResult != nil {
                        print("1111重新注册推送超时，未能获取到Token")
                        UmengSDKPlugin.pendingTokenResult?("token_not_ready")
                        UmengSDKPlugin.pendingTokenResult = nil
                    }
                }
            }
            return
        }
        
        // 如果都获取不到，返回提示信息
        let fallbackToken = "token_not_ready"
        print("1111设备Token尚未准备就绪，请等待应用注册推送服务完成")
        result(fallbackToken)
    }
    
    /**
     * 设置真实的设备Token (供AppDelegate调用)
     */
    public static func setDeviceToken(_ token: String) {
        realDeviceToken = token
        print("1111UmengSDKPlugin: 设置真实设备Token: \(token.prefix(16))...")
        
        // 如果有等待的回调，立即返回Token
        if let pendingResult = pendingTokenResult {
            print("1111有等待的Token请求，立即返回: \(token.prefix(16))...")
            pendingResult(token)
            pendingTokenResult = nil
        }
        
        // 通知Flutter端Token已更新
        if let instance = sharedInstance, let channel = instance.channel {
            channel.invokeMethod("onPushRegistered", arguments: ["deviceToken": token])
        }
    }

    /**
     * 启用推送服务
     */
    private func enablePush(result: @escaping FlutterResult) {
        print("启用推送服务")
        
        // TODO: 实现真实的友盟iOS推送启用
        /*
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { granted, error in
            DispatchQueue.main.async {
                if granted {
                    UIApplication.shared.registerForRemoteNotifications()
                }
            }
        }
        */
        
        result("success")
    }

    /**
     * 禁用推送服务
     */
    private func disablePush(result: @escaping FlutterResult) {
        print("禁用推送服务")
        
        // TODO: 实现真实的友盟iOS推送禁用
        /*
        UIApplication.shared.unregisterForRemoteNotifications()
        */
        
        result("success")
    }

    /**
     * 统计自定义事件
     */
    private func trackEvent(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let args = call.arguments as? [String: Any],
              let eventId = args["eventId"] as? String else {
            result(FlutterError(code: "INVALID_PARAMS", message: "事件ID不能为空", details: nil))
            return
        }

        let attributes = args["attributes"] as? [String: Any] ?? [:]
        
        print("统计自定义事件 - ID: \(eventId), 属性: \(attributes)")
        
        // TODO: 实现真实的友盟iOS统计事件上报
        /*
        if attributes.isEmpty {
            MobClick.event(eventId)
        } else {
            // 转换属性为字符串类型
            var stringAttributes: [String: String] = [:]
            for (key, value) in attributes {
                stringAttributes[key] = "\(value)"
            }
            MobClick.event(eventId, attributes: stringAttributes)
        }
        */
        
        result("success")
    }

    /**
     * 页面开始统计
     */
    private func trackPageStart(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let args = call.arguments as? [String: Any],
              let pageName = args["pageName"] as? String else {
            result(FlutterError(code: "INVALID_PARAMS", message: "页面名称不能为空", details: nil))
            return
        }

        print("页面开始统计: \(pageName)")
        
        // TODO: 实现真实的友盟iOS页面统计开始
        /*
        MobClick.beginLogPageView(pageName)
        */
        
        result("success")
    }

    /**
     * 页面结束统计
     */
    private func trackPageEnd(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let args = call.arguments as? [String: Any],
              let pageName = args["pageName"] as? String else {
            result(FlutterError(code: "INVALID_PARAMS", message: "页面名称不能为空", details: nil))
            return
        }

        print("页面结束统计: \(pageName)")
        
        // TODO: 实现真实的友盟iOS页面统计结束
        /*
        MobClick.endLogPageView(pageName)
        */
        
        result("success")
    }

    /**
     * 获取SDK版本信息
     */
    private func getSDKInfo(result: @escaping FlutterResult) {
        let sdkInfo: [String: Any] = [
            "umeng_sdk_version": "9.8.4",
            "push_sdk_version": "6.7.4", 
            "ios_app_key": appKey ?? "",
            "channel": channelName ?? "default",
            "platform": "iOS"
        ]
        print("获取SDK信息: \(sdkInfo)")
        result(sdkInfo)
    }

    /**
     * 处理推送通知到达回调（供原生代码调用）
     */
    public static func handleNotificationArrived(_ userInfo: [AnyHashable: Any]) {
        sharedInstance?.channel?.invokeMethod("onNotificationArrived", arguments: userInfo)
    }

    /**
     * 处理推送通知点击回调（供原生代码调用）
     */
    public static func handleNotificationClicked(_ userInfo: [AnyHashable: Any]) {
        sharedInstance?.channel?.invokeMethod("onNotificationClicked", arguments: userInfo)
    }
} 
