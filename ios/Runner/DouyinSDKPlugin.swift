import Flutter
import UIKit
import Foundation

// 抖音SDK相关导入
import DouyinOpenSDK

/**
 * 抖音SDK Flutter插件 - iOS端
 * 处理Flutter端与iOS抖音SDK的桥接通信
 */
public class DouyinSDKPlugin: NSObject, FlutterPlugin {
    
    private static let channelName = "com.chanxuan.douyin"
    private var channel: FlutterMethodChannel?
    
    // 抖音SDK初始化状态
    private var isSDKInitialized = false
    private var clientKey: String?
    private var clientSecret: String?
    
    // 单例实例，用于回调处理
    private static var sharedInstance: DouyinSDKPlugin?
    
    /**
     * 注册插件 - Flutter自动调用
     */
    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(name: channelName, binaryMessenger: registrar.messenger())
        let instance = DouyinSDKPlugin()
        instance.channel = channel
        registrar.addMethodCallDelegate(instance, channel: channel)
        
        // 设置为单例，用于回调处理
        sharedInstance = instance
        
        print("DouyinSDKPlugin registered successfully")
    }
    
    /**
     * 处理Flutter方法调用
     */
    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "initKey":
            initKey(call, result: result)
        case "shareToEditPage":
            shareToEditPage(call, result: result)
        case "isDouyinInstalled":
            isDouyinInstalled(result: result)
        case "getDouyinVersion":
            getDouyinVersion(result: result)
        default:
            result(FlutterMethodNotImplemented)
        }
    }
    
    /**
     * 初始化抖音SDK
     */
    private func initKey(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let args = call.arguments as? [String: Any],
              let clientKey = args["clientKey"] as? String,
              let clientSecret = args["clientSecret"] as? String else {
            result(FlutterError(code: "INVALID_PARAMS", message: "ClientKey和ClientSecret不能为空", details: nil))
            return
        }
        
        self.clientKey = clientKey
        self.clientSecret = clientSecret
        
        // 真实的抖音SDK初始化 - 简化版本
        DouyinOpenSDKApplicationDelegate.sharedInstance().application(
            UIApplication.shared,
            didFinishLaunchingWithOptions: nil
        )
        
        // 假设初始化成功（因为上面的方法返回void）
        isSDKInitialized = true
        
        result("success")
        print("抖音SDK初始化成功: clientKey=\(clientKey)")
    }
    
    /**
     * 分享视频到抖音编辑页面
     */
    private func shareToEditPage(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard isSDKInitialized else {
            result(FlutterError(code: "SDK_NOT_INITIALIZED", message: "请先初始化抖音SDK", details: nil))
            return
        }
        
        guard let args = call.arguments as? [String: Any],
              let videoPathList = args["videoPathList"] as? [String] else {
            result(FlutterError(code: "INVALID_PARAMS", message: "参数无效", details: nil))
            return
        }
        
        if videoPathList.isEmpty {
            result(FlutterError(code: "EMPTY_VIDEO_LIST", message: "视频路径列表不能为空", details: nil))
            return
        }
        
        // 首先检查抖音是否安装
        guard DouyinOpenSDKApplicationDelegate.sharedInstance().isAppInstalled() else {
            result(FlutterError(code: "APP_NOT_INSTALLED", message: "请先安装抖音应用", details: nil))
            print("未安装抖音")
            return
        }
        
        let hashTagList = args["hashTagList"] as? [String] ?? []
        let shareToPublish = args["shareToPublish"] as? Bool ?? false
        let state = args["state"] as? String ?? ""
        let appTitle = args["appTitle"] as? String ?? ""
        let description = args["description"] as? String ?? ""
        
        // 使用参考代码的正确API
        let req = DouyinOpenSDKShareRequest()
        
        // 设置分享标题
        req.title = DouyinOpenSDKShareTitle()
        req.title.text = appTitle.isEmpty ? description : appTitle
        
        // 设置分享的上下文，用于回调识别
        req.state = state.isEmpty ? "flutter_share_\(Date().timeIntervalSince1970)" : state
        
        // 设置分享的资源类型为视频
        req.mediaType = .video
        
        // 设置要分享的资源标识符（iOS使用localIdentifier）
        req.localIdentifiers = videoPathList
        
        // 设置目标应用为自动选择
        req.targetApp = .auto
        
        // 设置分享的目标页面
        req.landedPageType = shareToPublish ? .publish : .edit
        
        // 设置为公开状态
        req.privateStatus = .public
        
        // 使用新的分享能力
        req.useNewShareAbility = true
        req.shareAction = .typePublishMedia
        
        // 执行分享
        let shareSuccess = req.send() { [weak self] response in
            DispatchQueue.main.async {
                print("抖音分享回调: isSucceed=\(response.isSucceed), shareState=\(response.shareState.rawValue)")
                
                let resultString = response.isSucceed ? "success" : "failed"
                self?.handleShareResponse(response: resultString)
            }
        }
        
        print("抖音分享请求发送: \(shareSuccess)")
        
        if shareSuccess {
            result("success")
            print("真实分享到抖音成功: 视频数量=\(videoPathList.count)")
        } else {
            result(FlutterError(code: "SHARE_FAILED", message: "分享到抖音失败", details: nil))
            print("抖音分享失败")
        }
    }
    
    /**
     * 检查抖音是否已安装
     */
    private func isDouyinInstalled(result: @escaping FlutterResult) {
        // 使用正确的API检查
        let isInstalled = DouyinOpenSDKApplicationDelegate.sharedInstance().isAppInstalled()
        result(isInstalled)
        print("抖音安装状态检查: \(isInstalled)")
    }
    
    /**
     * 获取抖音版本信息
     */
    private func getDouyinVersion(result: @escaping FlutterResult) {
        // iOS端无法直接获取其他应用的版本信息
        result(nil)
        print("iOS端无法获取抖音版本信息")
    }
    
    /**
     * 处理分享回调结果
     */
    private func handleShareResponse(response: String) {
        channel?.invokeMethod("onShareResult", arguments: response)
        print("抖音分享回调: \(response)")
    }
    
    /**
     * 处理从URL打开应用的回调 (在AppDelegate中调用)
     */
    public static func handleOpenURL(_ url: URL) -> Bool {
        // 真实处理抖音回调URL
        let result = DouyinOpenSDKApplicationDelegate.sharedInstance().application(
            UIApplication.shared,
            open: url,
            sourceApplication: nil,
            annotation: nil
        )
        
        print("处理抖音回调URL: \(url)")
        
        // 通知Flutter端处理回调
        if let instance = sharedInstance {
            let responseString = result ? "success" : "failed"
            instance.handleShareResponse(response: responseString)
        }
        
        return result
    }
} 
