import UIKit
import Flutter
import GPUImage
import AVFoundation
import MetalPetal
import MetalKit
import ATAuthSDK
import UserNotifications // 用于推送通知
import UMCommon // 友盟基础库
import UMPush // 友盟推送库

// UIColor扩展，支持十六进制颜色
extension UIColor {
    convenience init(hexString: String) {
        let hex = hexString.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int = UInt64()
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(red: CGFloat(r) / 255, green: CGFloat(g) / 255, blue: CGFloat(b) / 255, alpha: CGFloat(a) / 255)
    }
}

// 阿里云一键登录管理类
class AliAuthManager: NSObject {
    
    static let shared = AliAuthManager()
    private var methodChannel: FlutterMethodChannel?
    private var isSDKInitialized = false
    
    override init() {
        super.init()
    }
    
    // 设置MethodChannel
    func setupChannel(binaryMessenger: FlutterBinaryMessenger) {
        methodChannel = FlutterMethodChannel(name: "ali_auth_channel", binaryMessenger: binaryMessenger)
        methodChannel?.setMethodCallHandler { [weak self] (call, result) in
            self?.handleMethodCall(call: call, result: result)
        }
    }
    
    // 处理方法调用
    private func handleMethodCall(call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "initSdk":
            guard let arguments = call.arguments as? [String: Any],
                  let androidKey = arguments["androidKey"] as? String,
                  let iosKey = arguments["iosKey"] as? String,
                  let isDebug = arguments["isDebug"] as? Bool else {
                result(FlutterError(code: "INVALID_ARGUMENTS", message: "参数错误", details: nil))
                return
            }
            initSDK(iosKey: iosKey, isDebug: isDebug, result: result)
            
        case "checkCellularDataEnable":
            checkCellularDataEnable(result: result)
            
        case "login":
            guard let arguments = call.arguments as? [String: Any],
                  let timeout = arguments["timeout"] as? Int else {
                result(FlutterError(code: "INVALID_ARGUMENTS", message: "参数错误", details: nil))
                return
            }
            startLogin(timeout: timeout, config: arguments, result: result)
            
        case "quitPage":
            quitPage(result: result)
            
        case "getCurrentCarrierName":
            getCurrentCarrierName(result: result)
            
        default:
            result(FlutterMethodNotImplemented)
        }
    }
    
    // 初始化SDK - 修复版本，正确设置初始化状态
    private func initSDK(iosKey: String, isDebug: Bool, result: @escaping FlutterResult) {
        print("AliAuth: 开始初始化iOS SDK，iosKey长度: \(iosKey.count)")
        
        // 验证key不为空
        guard !iosKey.isEmpty else {
            result([
                "resultCode": "600002",
                "msg": "iOS SecretKey为空",
                "success": false
            ])
            return
        }
        
        // 设置初始化参数
        let txCommonHandle = ATAuthSDK.TXCommonHandler.sharedInstance()
        txCommonHandle.setAuthSDKInfo(iosKey) { (hashable) in
            print("AliAuth: setAuthSDKInfo回调: \(String(describing: hashable))")
            
            // 延迟检查环境以确保SDK完全初始化
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                txCommonHandle.checkEnvAvailable(with: .loginToken) { (envHashable) in
            DispatchQueue.main.async {
                        guard let resultCode = envHashable?["resultCode"] as? String else {
                            result([
                                "resultCode": "600001",
                                "msg": "初始化回调异常",
                                "success": false
                            ])
                            return
                        }
                        
                        let isAvailable = resultCode == "600000"
                        if isAvailable {
                            // 只有在环境检查成功时才设置初始化状态
                    self?.isSDKInitialized = true
                    print("AliAuth: iOS SDK初始化成功")
                        } else {
                            print("AliAuth: iOS SDK初始化失败，环境不可用: \(resultCode)")
                        }
                        
                    result([
                            "resultCode": "600000", // 初始化成功
                            "data": isAvailable,
                            "msg": isAvailable ? "蜂窝网络可用" : "SDK初始化成功但环境不可用",
                        "success": true
                    ])
                    }
                }
            }
        }
    }
    
    // 检查蜂窝网络可用性
    private func checkCellularDataEnable(result: @escaping FlutterResult) {
        guard isSDKInitialized else {
            result([
                "resultCode": "600008",
                "data": false,
                "msg": "SDK未初始化"
            ])
            return
        }
        
        let txCommonHandle = ATAuthSDK.TXCommonHandler.sharedInstance()
        txCommonHandle.checkEnvAvailable(with: .loginToken) { (hashable) in
            DispatchQueue.main.async {
                guard let resultCode = hashable?["resultCode"] as? String else {
                    result([
                        "resultCode": "600009",
                        "data": false,
                        "msg": "检查环境异常"
                    ])
                    return
                }
                
                let isAvailable = resultCode == "600000"
                result([
                    "resultCode": resultCode,
                    "data": isAvailable,
                    "msg": isAvailable ? "蜂窝网络可用" : "蜂窝网络不可用"
                ])
            }
        }
    }
    
    // 存储当前的result回调
    private var currentResult: FlutterResult?
    
    // 开始一键登录 - 增强版本，参考成熟项目的处理逻辑
    private func startLogin(timeout: Int, config: [String: Any], result: @escaping FlutterResult) {
        guard isSDKInitialized else {
            result([
                "resultCode": "600008",
                "msg": "SDK未初始化",
                "data": nil
            ])
            return
        }
        
        // 获取当前的视图控制器
        guard let controller = UIApplication.shared.windows.first?.rootViewController else {
            result([
                "resultCode": "600002",
                "msg": "无法获取当前视图控制器",
                "data": nil
            ])
            return
        }
        
        // 保存result引用用于回调
        currentResult = result
        
        // 创建UI配置模型
        let model = createUIModel(from: config)
        
        ATAuthSDK.TXCommonHandler.sharedInstance().getLoginToken(withTimeout: TimeInterval(timeout) / 1000.0, controller: controller, model: model) { [weak self] (hashable) in
            DispatchQueue.main.async {
                self?.handleLoginTokenCallback(hashable: hashable)
            }
        }
    }
    
    // 创建UI配置模型 - 增强版本，参考成熟项目
    private func createUIModel(from config: [String: Any]) -> TXCustomModel {
        let model = TXCustomModel()
        let screenSize = UIScreen.main.bounds.size
        let screenWidth = screenSize.width
        let screenHeight = screenSize.height
        
        // 导航栏配置 - 默认隐藏，使用自定义背景
        model.navIsHidden = true
        model.navColor = UIColor.clear
        model.navTitle = NSAttributedString()
        
        // Logo配置 - 使用frameBlock精确控制位置
        if let logoImgPath = config["logoImgPath"] as? String {
            // 尝试从bundle或asset中加载logo
            if let logoImage = loadImageFromAssetConfig(logoImgPath) {
                model.logoImage = logoImage
                print("AliAuth: Logo图片加载成功: \(logoImgPath)")
            } else {
                print("AliAuth: Logo图片加载失败: \(logoImgPath)")
            }
        }
        
        let logoWidth = config["logoWidth"] as? Double ?? 128
        let logoHeight = config["logoHeight"] as? Double ?? 128
        let logoOffsetY = config["logoOffsetY"] as? Double ?? (screenHeight/2 - 242)
        
        model.logoFrameBlock = { (screenSize, superViewSize, frame) in
            var newFrame = frame
            newFrame.origin.x = screenWidth/2 - CGFloat(logoWidth/2)
            newFrame.origin.y = CGFloat(logoOffsetY)
            newFrame.size.width = CGFloat(logoWidth)
            newFrame.size.height = CGFloat(logoHeight)
            return newFrame
        }
        
        // Slogan配置
        let sloganText = config["sloganText"] as? String ?? ""
        if !sloganText.isEmpty {
            model.sloganText = NSAttributedString(string: sloganText, attributes: [
                NSAttributedString.Key.font: UIFont.systemFont(ofSize: 14),
                NSAttributedString.Key.foregroundColor: UIColor(hexString: "#666666")
            ])
            
            model.sloganFrameBlock = { (screenSize, superViewSize, frame) in
                var newFrame = frame
                newFrame.origin.y = screenHeight/2 - 120
                return newFrame
            }
        }
        
        // 登录按钮配置 - 使用渐变背景和NSAttributedString
        let logBtnText = config["logBtnText"] as? String ?? "本机号码一键登录"
        let logBtnTextColor = config["logBtnTextColor"] as? String ?? "#FFFFFF"
        let logBtnHeight = config["logBtnHeight"] as? Double ?? 44
        let logBtnOffsetY = config["logBtnOffsetY"] as? Double ?? (screenHeight/2 + 80)
        let logBtnMargin = config["logBtnMarginLeftAndRight"] as? Double ?? 15
        
        model.loginBtnText = NSAttributedString(string: logBtnText, attributes: [
            NSAttributedString.Key.foregroundColor: UIColor(hexString: logBtnTextColor)
        ])
        
        // 创建渐变背景按钮
        let buttonWidth = screenWidth - CGFloat(logBtnMargin * 2)
        let buttonHeight = CGFloat(logBtnHeight)
        let gradientColor = UIColor(hexString: "#2E2E33")
        
        if let gradientImage = createGradientImage(
            fromColor: gradientColor,
            toColor: gradientColor,
            size: CGSize(width: buttonWidth, height: buttonHeight),
            cornerRadius: 4
        ) {
            model.loginBtnBgImgs = [gradientImage, gradientImage, gradientImage]
        }
        
        model.loginBtnFrameBlock = { (screenSize, superViewSize, frame) in
            var newFrame = frame
            newFrame.origin.y = CGFloat(logBtnOffsetY)
            return newFrame
        }
        
        // 手机号显示配置
        let numberColor = config["numberColor"] as? String ?? "#2E2E33"
        let numFieldOffsetY = config["numFieldOffsetY"] as? Double ?? (screenHeight/2 + 25)
        
        model.numberColor = UIColor(hexString: numberColor)
        model.numberFrameBlock = { (screenSize, superViewSize, frame) in
            var newFrame = frame
            newFrame.origin.y = CGFloat(numFieldOffsetY)
            return newFrame
        }
        
        // 切换登录方式配置
        let switchAccText = config["switchAccText"] as? String ?? "其他方式登录"
        let switchAccTextColor = config["switchAccTextColor"] as? String ?? "#202629"
        let switchOffsetY = config["switchOffsetY"] as? Double ?? (screenHeight/2 + 148)
        
        model.changeBtnTitle = NSAttributedString(string: switchAccText, attributes: [
            NSAttributedString.Key.foregroundColor: UIColor(hexString: switchAccTextColor),
            NSAttributedString.Key.font: UIFont.systemFont(ofSize: 16)
        ])
        
        model.changeBtnFrameBlock = { (screenSize, superViewSize, frame) in
            var newFrame = frame
            newFrame = CGRect(x: CGFloat(logBtnMargin), y: CGFloat(switchOffsetY), width: buttonWidth, height: 44)
            return newFrame
        }
        
        // 隐私协议配置
        model.privacyOperatorPreText = "《"
        model.privacyOperatorSufText = "》"
        model.privacyAlignment = .center
        model.privacyColors = [
            UIColor(hexString: "#7A818B"),
            UIColor(hexString: "#2E2E33")
        ]
        
        let protocolOneName = config["protocolOneName"] as? String ?? "《用户协议》"
        let protocolOneURL = config["protocolOneURL"] as? String ?? "https://h5app.chanxuan.com/h5/kj/user"
        let protocolTwoName = config["protocolTwoName"] as? String ?? "《隐私政策》"
        let protocolTwoURL = config["protocolTwoURL"] as? String ?? "https://h5app.chanxuan.com/h5/kj/privacy"
        
        model.privacyOne = [protocolOneName, protocolOneURL]
        model.privacyTwo = [protocolTwoName, protocolTwoURL]
        
        model.privacyFrameBlock = { (screenSize, superViewSize, frame) in
            var newFrame = frame
            newFrame.size.width = 285
            return newFrame
        }
        
        let backBtn = UIButton()
        backBtn.setTitle("取消", for: .normal)
        backBtn.titleLabel?.font = UIFont.init(name: "PingFangSC-Regular", size: 14)
        backBtn.setTitleColor(UIColor.init(hexString: "#666666"), for: .normal)
        backBtn.frame = CGRect(x: 25, y: 56, width: 40, height: 40)
        backBtn.addTarget(self, action: #selector(backBtnAction), for: .touchUpInside)
        
        model.customViewBlock = { (superView) in
            superView.addSubview(backBtn)
        }
        
        // 添加自定义背景和取消按钮
        setupCustomBackground(model: model, config: config, screenSize: screenSize)
        
        return model
    }
    
    @objc func backBtnAction() {
        print("AliAuth: 用户点击取消按钮")
        
        // 关闭一键登录页面
        ATAuthSDK.TXCommonHandler.sharedInstance().cancelLoginVC(animated: true) {
            print("AliAuth: 一键登录页面已关闭")
        }
        
        // 通知Flutter端用户取消登录
        completeLoginWithError("700000", "用户取消登录")
    }
    
    // 创建渐变图片
    private func createGradientImage(fromColor: UIColor, toColor: UIColor, size: CGSize, cornerRadius: CGFloat) -> UIImage? {
        let rect = CGRect(origin: .zero, size: size)
        UIGraphicsBeginImageContextWithOptions(size, false, 0)
        
        guard let context = UIGraphicsGetCurrentContext() else { return nil }
        
        // 创建圆角路径
        let path = UIBezierPath(roundedRect: rect, cornerRadius: cornerRadius)
        path.addClip()
        
        // 创建渐变
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let colors = [fromColor.cgColor, toColor.cgColor]
        guard let gradient = CGGradient(colorsSpace: colorSpace, colors: colors as CFArray, locations: nil) else {
            UIGraphicsEndImageContext()
            return nil
        }
        
        // 绘制渐变
        context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: size.height), options: [])
        
        let image = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()
        
        return image
    }
    
    // 从asset配置加载图片 - 增强版本
    private func loadImageFromAssetConfig(_ path: String) -> UIImage? {
        print("AliAuth: 尝试加载图片，原始路径: \(path)")
        
        // 1. 直接尝试加载（可能是iOS图片集名称）
        if let image = UIImage(named: path) {
            print("AliAuth: 通过直接名称加载成功: \(path)")
            return image
        }
        
        // 2. 从文件路径中提取图片名称
        var imageName = path
        
        // 移除asset/前缀
        if imageName.hasPrefix("asset/") {
            imageName = String(imageName.dropFirst(6))
            print("AliAuth: 移除asset/前缀后: \(imageName)")
        }
        
        // 移除onekeylogin/前缀
        if imageName.hasPrefix("onekeylogin/") {
            imageName = String(imageName.dropFirst(12))
            print("AliAuth: 移除onekeylogin/前缀后: \(imageName)")
        }
        
        // 移除文件扩展名
        if let dotIndex = imageName.lastIndex(of: ".") {
            imageName = String(imageName[..<dotIndex])
            print("AliAuth: 移除扩展名后: \(imageName)")
        }
        
        // 3. 尝试加载处理后的图片名称
        if let image = UIImage(named: imageName) {
            print("AliAuth: 通过处理后名称加载成功: \(imageName)")
            return image
        }
        
        // 4. 常见的iOS图片名称映射
        let imageNameMap: [String: String] = [
            "ali_login_logo": "ali_login_logo",
            "ali_login_back": "ali_login_back", 
            "ali_login_bg": "ali_login_bg",
            "login_btn_normal": "login_btn_normal",
            "check_off": "check_off",
            "check_on": "check_on",
            "ali_login_back_web": "ali_login_back_web"
        ]
        
        if let mappedName = imageNameMap[imageName], let image = UIImage(named: mappedName) {
            print("AliAuth: 通过映射名称加载成功: \(mappedName)")
            return image
        }
        
        print("AliAuth: 所有加载方式都失败了，路径: \(path)")
        return nil
    }
    
    // 从asset加载图片 - 保留旧方法兼容性
    private func loadImageFromAsset(_ path: String) -> UIImage? {
        return loadImageFromAssetConfig(path)
    }
    
    // 设置自定义背景和控件
    private func setupCustomBackground(model: TXCustomModel, config: [String: Any], screenSize: CGSize) {
        let screenWidth = screenSize.width
        
        // 背景图片配置 - 使用正确的属性名
        if let pageBackgroundPath = config["pageBackgroundPath"] as? String {
            if let backgroundImage = loadImageFromAssetConfig(pageBackgroundPath) {
                // 通过customViewBlock添加背景图片，因为TXCustomModel可能没有直接的背景图片属性
                print("AliAuth: 背景图片加载成功: \(pageBackgroundPath)")
                // 可以在customViewBlock中设置背景
            } else {
                print("AliAuth: 背景图片加载失败: \(pageBackgroundPath)")
            }
        }
        
        // 导航返回按钮图片 - 使用正确的属性名
        if let navReturnImgPath = config["navReturnImgPath"] as? String {
            if let returnImage = loadImageFromAssetConfig(navReturnImgPath) {
                // 可能需要使用不同的属性名或通过其他方式设置
                print("AliAuth: 导航返回图片加载成功: \(navReturnImgPath)")
            }
        }
        
        // 协议勾选框图片 - 暂时注释，等确认正确的属性名
        if let uncheckedImgPath = config["uncheckedImgPath"] as? String {
            if let uncheckedImage = loadImageFromAssetConfig(uncheckedImgPath) {
                // TODO: 需要确认TXCustomModel的正确属性名来设置勾选框图片
                print("AliAuth: 未勾选图片加载成功: \(uncheckedImgPath)")
            }
        }
        
        if let checkedImgPath = config["checkedImgPath"] as? String {
            if let checkedImage = loadImageFromAssetConfig(checkedImgPath) {
                // TODO: 需要确认TXCustomModel的正确属性名来设置勾选框图片
                print("AliAuth: 已勾选图片加载成功: \(checkedImgPath)")
            }
        }
    }
    
    // 处理登录Token回调 - 详细的状态处理
    private func handleLoginTokenCallback(hashable: [AnyHashable: Any]?) {
        print("AliAuth: 一键登录页面回调 \(String(describing: hashable))")
        
        guard let hashable = hashable,
              let resultCode = hashable["resultCode"] as? String else {
            completeLoginWithError("600001", "回调数据异常")
            return
        }
        
        let resultCodeInt = Int(resultCode) ?? 0
        
        switch resultCodeInt {
        case 700000:
            // 点击授权页返回按钮 - 用户取消
            print("AliAuth: 用户点击返回按钮取消登录")
            completeLoginWithError("700000", "用户取消登录")
            
        case 700001:
            // 点击切换其他登录方式
            print("AliAuth: 用户选择切换登录方式")
            completeLoginWithError("700001", "切换其他登录方式")
            
        case 700002:
            // 点击登录按钮事件，检查协议勾选状态
            if let isChecked = hashable["isChecked"] as? Int {
                print("AliAuth: 协议勾选状态 isChecked = \(isChecked)")
                if isChecked == 0 {
                    // 协议未勾选，提示用户
                    completeLoginWithError("700002", "请先阅读并同意服务协议")
                    return
                }
            }
            // 协议已勾选，继续等待Token获取
            print("AliAuth: 用户已同意协议，等待Token获取...")
            
        case 700003:
            // 点击check box事件
            print("AliAuth: 用户点击协议勾选框")
            
        case 700004:
            // 点击协议富文本文字
            print("AliAuth: 用户点击协议文本")
            
        case 600000:
            // 成功获取Token
            print("AliAuth: 成功获取Token")
            if let token = hashable["token"] as? String {
                completeLoginWithSuccess(token)
            } else {
                completeLoginWithError("600001", "Token数据异常")
            }
            
        case 600001, 600002:
            // 授权页唤起成功或其他中间状态
            print("AliAuth: 授权页唤起成功，等待用户操作... (resultCode: \(resultCode))")
            // 这是中间状态，不需要立即回调Flutter，继续等待用户操作
            
        case 600015:
            // 获取Token超时
            print("AliAuth: 获取Token超时")
            completeLoginWithError("600015", "登录超时，请重试")
            
        case 600012:
            // 终端不支持认证
            print("AliAuth: 当前设备不支持一键登录")
            completeLoginWithError("600012", "当前设备不支持一键登录")
            
        default:
            // 其他错误情况
            let errorMsg = hashable["msg"] as? String ?? "未知错误"
            print("AliAuth: 登录失败，错误码: \(resultCode), 错误信息: \(errorMsg)")
            completeLoginWithError(resultCode, errorMsg)
        }
    }
    
    // 登录成功回调
    private func completeLoginWithSuccess(_ token: String) {
        guard let result = currentResult else { return }
        
                        result([
                            "resultCode": "600000",
                            "msg": "登录成功",
                            "data": [
                                "token": token,
                                "accessToken": token
                            ]
                        ])
        currentResult = nil
    }
    
    // 登录失败回调
    private func completeLoginWithError(_ code: String, _ message: String) {
        guard let result = currentResult else { return }
        
                    result([
            "resultCode": code,
            "msg": message,
                        "data": nil
                    ])
        currentResult = nil
    }
    
    // 解析token结果
    private func parseTokenFromResult(_ resultMsg: String?) -> [String: Any]? {
        guard let resultMsg = resultMsg,
              let data = resultMsg.data(using: .utf8) else {
            return nil
        }
        
        do {
            let json = try JSONSerialization.jsonObject(with: data, options: [])
            return json as? [String: Any]
        } catch {
            print("AliAuth: Token解析错误: \(error)")
            return nil
        }
    }
    
    // 退出授权页面
    private func quitPage(result: @escaping FlutterResult) {
        ATAuthSDK.TXCommonHandler.sharedInstance().cancelLoginVC(animated: true) {
            result("success")
        }
    }
    
    // 获取当前运营商名称
    private func getCurrentCarrierName(result: @escaping FlutterResult) {
        // iOS端暂时返回默认值
        result("Unknown")
    }
}

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    let controller = window?.rootViewController as! FlutterViewController

    let channel1 = FlutterMethodChannel(name: "com.cx.flutter.native/channel", binaryMessenger: controller.binaryMessenger)
    channel1.setMethodCallHandler { (call, result) in
          if call.method == "navigateToVideoClip" {
            VideoClipNavigationHandler.handleNavigateToVideoClip(call: call, result: result)
          } else if call.method == "navigateDuplicateRemovalp" {
            navigateDuplicateRemovalpHandler.Removalp(call: call, result: result)
          } else if call.method == "cancelDuplicateRemovalp" {
            navigateDuplicateRemovalpHandler.cancelDuplicateRemovalp(call: call, result: result)
          } else {
            result(FlutterMethodNotImplemented)
          }
        }


    // 注册阿里云一键登录管理器
    AliAuthManager.shared.setupChannel(binaryMessenger: controller.binaryMessenger)

    // 手动注册抖音SDK插件
    let douyinPlugin = DouyinSDKPlugin()
    DouyinSDKPlugin.register(with: self.registrar(forPlugin: "DouyinSDKPlugin")!)

    GeneratedPluginRegistrant.register(with: self)
    
    // 注册友盟SDK插件
    UmengSDKPlugin.register(with: self.registrar(forPlugin: "UmengSDKPlugin")!)
    
    // 设置推送通知中心代理
    if #available(iOS 10.0, *) {
        UNUserNotificationCenter.current().delegate = self
        // 请求推送权限
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { granted, error in
            if granted {
                print("推送权限已授权")
            } else {
                print("推送权限被拒绝: \(error?.localizedDescription ?? "未知错误")")
            }
        }
    }
    
    // 注册远程推送
    application.registerForRemoteNotifications()
    
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
  
  // 处理URL回调 - 抖音分享回调
  override func application(_ app: UIApplication, open url: URL, options: [UIApplication.OpenURLOptionsKey: Any] = [:]) -> Bool {
    // 处理抖音回调
    if DouyinSDKPlugin.handleOpenURL(url) {
      return true
    }
    
    // 处理其他URL schemes
    return super.application(app, open: url, options: options)
  }
}

// MARK: - 友盟推送处理扩展
extension AppDelegate {
    // MARK: - 获取token
    override func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        var deviceId = String()
        if #available(iOS 13.0, *) {
            let bytes = [UInt8](deviceToken)
            for item in bytes {
                deviceId += String(format:"%02x", item&0x000000FF)
            }
            print("iOS 13 deviceToken：\(deviceId)")
        } else {
            let device = NSData(data: deviceToken)
            deviceId = device.description.replacingOccurrences(of:"<", with:"").replacingOccurrences(of:">", with:"").replacingOccurrences(of:" ", with:"")
            print("我的deviceToken：\(deviceId)")
        }
        
        //友盟deviceID
        let deviceID = UMConfigure.deviceIDForIntegration()
        print("集成测试的deviceID \(deviceID ?? "获取失败")")
        
        if deviceId.count > 0 {
            UMessage.registerDeviceToken(deviceToken)
            
            // 设置真实的设备Token到UmengSDKPlugin
            UmengSDKPlugin.setDeviceToken(deviceId)
        }
    }
    
    override func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        print("推送Token注册失败:\(error.localizedDescription)")
        
        // 通过MethodChannel通知Flutter端Token获取失败
        if let channel = _umengChannel {
            channel.invokeMethod("onPushRegisterFailed", arguments: [
                "errorCode": "\(error._code)",
                "errorDesc": error.localizedDescription
            ])
        }
    }
    
    //iOS10新增：处理前台收到通知的代理方法
    override func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        let isTrigger = notification.request.trigger?.isKind(of: UNPushNotificationTrigger.self) ?? false
        let userInfo = notification.request.content.userInfo
        
        if isTrigger {
            UMessage.setAutoAlert(false)
            UMessage.didReceiveRemoteNotification(userInfo)
            notificationNewPushData(userInfo)
        } else {
            //应用处于前台时的本地推送接受
            notificationNewPushData(userInfo)
        }
        
        completionHandler([.sound,.badge,.alert])
    }
    
    override func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        let isTrigger = response.notification.request.trigger?.isKind(of: UNPushNotificationTrigger.self) ?? false
        let userInfo = response.notification.request.content.userInfo
        
        if isTrigger {
            UMessage.didReceiveRemoteNotification(userInfo)
            notificationNewPushData(userInfo)
        } else {
            //应用处于前台时的本地推送接受
            notificationNewPushData(userInfo)
        }
        
        completionHandler()
    }
    
    // 处理撤销推送
    override func application(_ application: UIApplication, didReceiveRemoteNotification userInfo: [AnyHashable : Any], fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void) {
        //过滤掉Push的撤销功能，因为PushSDK内部已经调用的completionHandler(UIBackgroundFetchResultNewData)，
        //防止两次调用completionHandler引起崩溃
        if let _ = userInfo["aps.recall"] {
            completionHandler(.newData)
        }
    }
    
    private func notificationNewPushData(_ userInfo: Dictionary<AnyHashable, Any>) {
        print("收到推送数据: \(userInfo)")
        
        // 通过MethodChannel通知Flutter端收到推送
        if let channel = _umengChannel {
            var flutterData: [String: Any] = [:]
            
            // 解析推送内容
            if let aps = userInfo["aps"] as? [String: Any] {
                if let alert = aps["alert"] as? String {
                    flutterData["alert"] = alert
                } else if let alertDict = aps["alert"] as? [String: Any] {
                    flutterData["alert"] = alertDict["body"] ?? ""
                    flutterData["title"] = alertDict["title"] ?? ""
                }
                
                if let badge = aps["badge"] as? Int {
                    flutterData["badge"] = badge
                }
                
                if let sound = aps["sound"] as? String {
                    flutterData["sound"] = sound
                }
            }
            
            // 添加自定义数据
            for (key, value) in userInfo {
                if key as? String != "aps" {
                    if let stringKey = key as? String {
                        flutterData[stringKey] = value
                    }
                }
            }
            
            // 判断是点击推送还是收到推送（这里简化处理，实际中需要根据具体情况判断）
            channel.invokeMethod("onNotificationArrived", arguments: flutterData)
        }
        
        // 原有的推送处理逻辑（如果需要的话）
        if let type = userInfo["type"] as? String {
            // self.pushViewModel.handlePushEvent(type: type, data: userInfo["object_id"])
            print("推送类型: \(type), 数据: \(userInfo["object_id"] ?? "无数据")")
        }
    }
    
    // 添加MethodChannel引用
    private var _umengChannel: FlutterMethodChannel? {
        guard let controller = window?.rootViewController as? FlutterViewController else {
            return nil
        }
        return FlutterMethodChannel(name: "com.chanxuan.umeng", binaryMessenger: controller.binaryMessenger)
    }
    
    // Universal Links处理 - 解决微信分享二次跳转问题
    override func application(_ application: UIApplication, 
                            continue userActivity: NSUserActivity, 
                            restorationHandler: @escaping ([UIUserActivityRestoring]?) -> Void) -> Bool {
        
        print("🔗 Universal Links 被调用")
        print("🔗 Activity Type: \(userActivity.activityType)")
        
        if userActivity.activityType == NSUserActivityTypeBrowsingWeb {
            if let url = userActivity.webpageURL {
                print("🔗 Universal Links URL: \(url.absoluteString)")
                
                // 处理微信回调
                if url.absoluteString.contains("wechat/callback") {
                    print("🔗 处理微信回调")
                    return true
                }
            }
        }
        
        return super.application(application, continue: userActivity, restorationHandler: restorationHandler)
    }
}
