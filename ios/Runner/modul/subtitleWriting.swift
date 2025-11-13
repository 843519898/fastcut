import UIKit
import AVFoundation
import MetalPetal
import MetalKit
import ImageIO
import Darwin.Mach
import CoreText // 新增：用于本地字体注册

public class subtitleWriting {

//    public static var subtitleURL: String = ""
    public static var subtitles: [Any] = []
    public static var font_default: Any = {}


    /// 字幕事件数据结构
    public struct SubtitleEvent {
        public let startTime: TimeInterval    // 开始时间（秒）
        public let endTime: TimeInterval      // 结束时间（秒）
        public let text: String              // 字幕文本（已处理换行符）
        public let style: String             // 样式名称
        
        /// 公共初始化方法
        public init(startTime: TimeInterval, endTime: TimeInterval, text: String, style: String) {
            self.startTime = startTime
            self.endTime = endTime
            self.text = text
            self.style = style
        }

        /// 检查指定时间是否在字幕显示范围内
        public func isVisible(at time: TimeInterval) -> Bool {
            return time >= startTime && time <= endTime
        }
    }

    /// ASS字幕样式数据结构
    public struct SubtitleStyle {
       public let name: String              // 样式名称
       public let fontSize: CGFloat         // 字体大小
       public let alignment: Int           // 对齐方式 (1-9)
       public let marginLeft: CGFloat      // 左边距
       public let marginRight: CGFloat     // 右边距
       public let marginVertical: CGFloat  // 垂直边距
       
       /// 公共初始化方法
       public init(name: String, fontSize: CGFloat, alignment: Int, marginLeft: CGFloat, marginRight: CGFloat, marginVertical: CGFloat) {
           self.name = name
           self.fontSize = fontSize
           self.alignment = alignment
           self.marginLeft = marginLeft
           self.marginRight = marginRight
           self.marginVertical = marginVertical
       }
    }

    private static var subtitleEvents: [SubtitleEvent] = []

/// 高效字幕渲染缓存系统
    private static var subtitleImageCache: [String: MTIImage] = [:]  // 字幕文本 -> 渲染图像
    private static var lastVisibleSubtitleTexts: [String] = []       // 上一帧的字幕文本
    private static var cachedSubtitleImage: MTIImage?
    private static var subtitleStyles: [String: SubtitleStyle] = [:]
// ========== 字幕功能实现 ==========

    /// 解析样式行
    /// - Parameters:
    ///   - line: 样式行内容
    ///   - formatColumns: 格式列定义
    /// - Returns: 解析出的样式，如果解析失败返回nil
    public static func parseStyleLine(line: String, formatColumns: [String]) -> SubtitleStyle? {
        let values = line.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) }

        guard values.count >= formatColumns.count else {
            print("❌ 样式行值数量不匹配: \(values.count) vs \(formatColumns.count)")
            return nil
        }

        var styleName = "Default"
        var fontSize: CGFloat = 80 // 默认字体大小改为24
        var alignment = 2
        var marginL: CGFloat = 10
        var marginR: CGFloat = 10
        var marginV: CGFloat = 300

        for (index, column) in formatColumns.enumerated() {
            if index < values.count {
                let value = values[index]
                switch column {
                case "Name":
                    styleName = value
                case "Fontsize":
                    fontSize = CGFloat(Int(value) ?? 80) // 默认24
                case "Alignment":
                    alignment = Int(value) ?? 2
                case "MarginL":
                    marginL = CGFloat(Int(value) ?? 10)
                case "MarginR":
                    marginR = CGFloat(Int(value) ?? 10)
                case "MarginV":
                    marginV = CGFloat(Int(value) ?? 300)
                default:
                    break
                }
            }
        }

        return SubtitleStyle(
            name: styleName,
            fontSize: fontSize,
            alignment: alignment,
            marginLeft: marginL,
            marginRight: marginR,
            marginVertical: marginV
        )
    }

    /// 解析对话行
    /// - Parameters:
    ///   - line: 对话行内容
    ///   - formatColumns: 格式列定义
    /// - Returns: 解析出的字幕事件，如果解析失败返回nil
    public static func parseDialogueLine(line: String, formatColumns: [String]) -> SubtitleEvent? {
        let values = line.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) }

        guard values.count >= formatColumns.count else {
            print("❌ 对话行值数量不匹配: \(values.count) vs \(formatColumns.count)")
            return nil
        }

        var startTime: TimeInterval = 0
        var endTime: TimeInterval = 0
        var style = "Default"
        var text = ""

        for (index, column) in formatColumns.enumerated() {
            if index < values.count {
                let value = values[index]
                switch column {
                case "Start":
                    startTime = parseTimeString(value)
                case "End":
                    endTime = parseTimeString(value)
                case "Style":
                    style = value
                case "Text":
                    // Text可能包含逗号，需要特殊处理
                    if index < values.count {
                        let textComponents = Array(values[index...])
                        text = textComponents.joined(separator: ",")
                        // 处理ASS的换行符 \N
                        text = text.replacingOccurrences(of: "\\N", with: "\n")
                        // 移除其他ASS特殊标记（简单处理）
                        text = text.replacingOccurrences(of: "\\\\", with: "\\")
                    }
                default:
                    break
                }
            }
        }

        guard startTime < endTime, !text.isEmpty else {
            return nil
        }

        return SubtitleEvent(
            startTime: startTime,
            endTime: endTime,
            text: text,
            style: style
        )
    }

    /// 将ASS时间字符串转换为TimeInterval
    /// - Parameter timeString: ASS格式的时间字符串 (H:MM:SS.CC)
    /// - Returns: 对应的TimeInterval值
    public static func parseTimeString(_ timeString: String) -> TimeInterval {
        // ASS时间格式: H:MM:SS.CC (小时:分钟:秒.厘秒)
        let components = timeString.components(separatedBy: ":")
        guard components.count == 3 else { return 0 }

        let hours = Double(components[0]) ?? 0
        let minutes = Double(components[1]) ?? 0
        let secondsComponents = components[2].components(separatedBy: ".")
        let seconds = Double(secondsComponents[0]) ?? 0
        let centiseconds = secondsComponents.count > 1 ? (Double(secondsComponents[1]) ?? 0) / 100.0 : 0

        return hours * 3600 + minutes * 60 + seconds + centiseconds
    }

    /// 获取指定时间的可见字幕
    /// - Parameter currentTime: 当前时间（秒）
    /// - Returns: 可见的字幕事件数组
    public static func getVisibleSubtitles(at currentTime: TimeInterval) -> [SubtitleEvent] {
        return subtitleEvents.filter { $0.isVisible(at: currentTime) }
    }

    /// 清理字幕缓存 - 定期调用以释放内存
    public static func cleanSubtitleCache() {
        // 限制缓存大小，避免内存过多占用
        if subtitleImageCache.count > 50 {
            print("🧹 清理字幕缓存，当前缓存数量: \(subtitleImageCache.count)")
            subtitleImageCache.removeAll()
            print("✅ 字幕缓存已清空")
        }
    }

    /// 高效字幕图像获取 - 使用智能缓存系统
    /// - Parameters:
    ///   - subtitles: 要渲染的字幕数组
    ///   - videoSize: 视频尺寸
    /// - Returns: 渲染好的字幕MTIImage，如果没有字幕返回nil
    public static func getSubtitleImage(subtitles: [SubtitleEvent], videoSize: CGSize) -> MTIImage? {
        guard !subtitles.isEmpty else {
            // 清空缓存
            cachedSubtitleImage = nil
            lastVisibleSubtitleTexts = []
            return nil
        }

        // 获取当前字幕文本列表
        let currentSubtitleTexts = subtitles.map { $0.text }

        // 检查字幕是否发生变化
        if currentSubtitleTexts == lastVisibleSubtitleTexts, let cached = cachedSubtitleImage {
            // 字幕没有变化，直接返回缓存
            return cached
        }

        // 字幕发生变化，需要重新渲染
        print("📝 字幕变化，重新渲染：\(currentSubtitleTexts)")

        // 验证输入尺寸
        guard videoSize.width > 0 && videoSize.height > 0 else {
            print("❌ 字幕渲染：无效的视频尺寸 \(videoSize)")
            return nil
        }

        // 快速渲染新的字幕组合
        if let newImage = createSubtitleImageFast(subtitles: subtitles, videoSize: videoSize) {
            // 更新缓存
            cachedSubtitleImage = newImage
            lastVisibleSubtitleTexts = currentSubtitleTexts
            return newImage
        }

        return nil
    }

    /// 快速字幕渲染 - 修正坐标系版本
    /// - Parameters:
    ///   - subtitles: 要渲染的字幕数组
    ///   - videoSize: 视频尺寸
    /// - Returns: 渲染好的字幕MTIImage
    public static func createSubtitleImageFast(subtitles: [SubtitleEvent], videoSize: CGSize) -> MTIImage? {
        // 解析 font_default 字体样式
        var fontColor: UIColor = .white
        var outlineColor: UIColor = .black
        var outlineWidth: CGFloat = 0
        var fontName: String? = nil
        var fontLocalPath: String? = nil // 新增：本地字体路径
        var fontSize: CGFloat = 80 // 默认字体大小改为24
        // 解析 font_default 字典
        if let fontDict = font_default as? [String: Any] {
            if let colorStr = fontDict["color"] as? String {
                fontColor = UIColor(fromHexString: colorStr)
            }
            if let outline = fontDict["outline1"] as? [String: Any] {
                if let outlineColorStr = outline["color"] as? String {
                    outlineColor = UIColor(fromHexString: outlineColorStr)
                }
                if let width = outline["width"] as? CGFloat {
                    outlineWidth = width
                } else if let widthInt = outline["width"] as? Int {
                    outlineWidth = CGFloat(widthInt)
                }
            }
            if let name = fontDict["type"] as? String {
                fontName = name
            }
            if let localPath = fontDict["localFont"] as? String {
                fontLocalPath = localPath
            }
            if let size = fontDict["fontSize"] as? CGFloat {
                fontSize = size
            } else if let sizeInt = fontDict["fontSize"] as? Int {
                fontSize = CGFloat(sizeInt)
            }
        }
        // ====== 增加描边宽度，防止太细 ======
        outlineWidth += 10
        // =============================
        // 注册本地字体（如果有localFont）
        if let fontName = fontName, let fontLocalPath = fontLocalPath {
            _ = registerLocalFontIfNeeded(fontPath: fontLocalPath, fontName: fontName)
        }
        // 使用UIGraphicsImageRenderer确保坐标系正确
        let renderer = UIGraphicsImageRenderer(size: videoSize)
        let image = renderer.image { rendererContext in
            let context = rendererContext.cgContext
            context.clear(CGRect(origin: .zero, size: videoSize))
            // 批量渲染所有字幕
            for (index, subtitle) in subtitles.enumerated() {
                let style = subtitleStyles[subtitle.style] ?? SubtitleStyle(
                    name: "Default",
                    fontSize: fontSize, // 默认24
                    alignment: 2,
                    marginLeft: 40,
                    marginRight: 40,
                    marginVertical: 200
                )
                let marginBottom = style.marginVertical
                let marginLeft = style.marginLeft
                let marginRight = style.marginRight
                let textWidth = videoSize.width - marginLeft - marginRight
                // 创建段落样式
                let paragraphStyle = NSMutableParagraphStyle()
                paragraphStyle.alignment = .center
                paragraphStyle.lineBreakMode = .byWordWrapping
                // 选择字体
                var font: UIFont = UIFont.systemFont(ofSize: style.fontSize, weight: .medium)
                if let fontName = fontName, let customFont = UIFont(name: fontName, size: style.fontSize) {
                    font = customFont
                }
                // 组装属性
                let textAttributes: [NSAttributedString.Key: Any] = [
                    .font: font,
                    .foregroundColor: fontColor,
                    .paragraphStyle: paragraphStyle
                ]
                let attributedText = NSAttributedString(string: subtitle.text, attributes: textAttributes)
                let textBounds = attributedText.boundingRect(
                    with: CGSize(width: textWidth, height: CGFloat.greatestFiniteMagnitude),
                    options: [.usesLineFragmentOrigin, .usesFontLeading],
                    context: nil
                )
                let baseY = videoSize.height - marginBottom
                let textY = baseY - textBounds.height - CGFloat(index) * (textBounds.height + 15)
                let textRect = CGRect(
                    x: marginLeft,
                    y: textY,
                    width: textWidth,
                    height: textBounds.height
                )
                // 先绘制描边（如果宽度大于0）
                if outlineWidth > 0 {
                    let outlineAttributes: [NSAttributedString.Key: Any] = [
                        .font: font,
                        .strokeColor: outlineColor,
                        .strokeWidth: -outlineWidth, // 负值为描边
                        .foregroundColor: fontColor,
                        .paragraphStyle: paragraphStyle
                    ]
                    let outlineText = NSAttributedString(string: subtitle.text, attributes: outlineAttributes)
                    outlineText.draw(in: textRect)
                }
                // 再绘制文字本身
                attributedText.draw(in: textRect)
                print("📝 快速渲染字幕\(index + 1): \(subtitle.text.prefix(15))... Y位置: \(Int(textY))")
            }
        }
        guard let cgImage = image.cgImage else {
            print("❌ 快速字幕渲染：无法获取CGImage")
            return nil
        }
        return MTIImage(__cgImage: cgImage, options: [.SRGB: false], isOpaque: false)
    }

    /// 单个字幕文本渲染（用于预缓存）
    /// - Parameters:
    ///   - text: 字幕文本
    ///   - style: 字幕样式
    ///   - videoSize: 视频尺寸
    /// - Returns: 单个字幕的MTIImage
    public static func renderSingleSubtitle(text: String, style: SubtitleStyle, videoSize: CGSize) -> MTIImage? {
        // 检查缓存
        let cacheKey = "\(text)_\(style.fontSize)_\(videoSize.width)x\(videoSize.height)"
        if let cached = subtitleImageCache[cacheKey] {
            return cached
        }

        // 使用最简单的渲染方式
        let fontSize = style.fontSize // 这里会取到24
        let font = UIFont.systemFont(ofSize: fontSize, weight: .medium)

        let textAttributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: UIColor.white,
            .backgroundColor: UIColor.black.withAlphaComponent(0.7)
        ]

        let attributedText = NSAttributedString(string: text, attributes: textAttributes)

        // 计算实际需要的尺寸
        let textSize = attributedText.boundingRect(
            with: CGSize(width: videoSize.width - 80, height: CGFloat.greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            context: nil
        ).size

        // 创建最小必要的图像尺寸
        let imageSize = CGSize(
            width: min(textSize.width + 20, videoSize.width),
            height: min(textSize.height + 10, videoSize.height)
        )

        // 使用UILabel快速渲染（最高效）
        let label = UILabel(frame: CGRect(origin: .zero, size: imageSize))
        label.attributedText = attributedText
        label.numberOfLines = 0
        label.textAlignment = .center
        label.backgroundColor = UIColor.clear

        // 渲染为图像
        let renderer = UIGraphicsImageRenderer(size: imageSize)
        let image = renderer.image { _ in
            label.drawHierarchy(in: label.bounds, afterScreenUpdates: false)
        }

        guard let cgImage = image.cgImage else { return nil }

        let mtiImage = MTIImage(__cgImage: cgImage, options: [.SRGB: false], isOpaque: false)

        // 缓存结果
        subtitleImageCache[cacheKey] = mtiImage

        return mtiImage
    }

    // ========== 字幕功能实现结束 ==========

    /// 解析 Flutter 传递的 SRT 字幕数组
    /// - Returns: 是否解析成功
    public static func parseFlutterSubtitles() -> Bool {
        // Flutter 传递的 subtitles 是 [[String: Any]]
        guard let srtArray = subtitles as? [[String: Any]], !srtArray.isEmpty else {
            print("❌ Flutter subtitles 为空或格式错误")
            subtitleEvents = []
            return false
        }
        var tempEvents: [SubtitleEvent] = []
        for item in srtArray {
            // 解析 SRT 时间格式
            guard let startStr = item["start"] as? String,
                  let endStr = item["end"] as? String,
                  let text = item["text"] as? String else {
                continue
            }
            let startTime = parseSRTTimeString(startStr)
            let endTime = parseSRTTimeString(endStr)
            if startTime < endTime {
                let event = SubtitleEvent(startTime: startTime, endTime: endTime, text: text, style: "Default")
                tempEvents.append(event)
            }
        }
        subtitleEvents = tempEvents
        print("✅ Flutter SRT 字幕解析完成，共 \(tempEvents.count) 条")
        // 清空旧缓存
        subtitleImageCache.removeAll()
        cachedSubtitleImage = nil
        lastVisibleSubtitleTexts = []
        return !tempEvents.isEmpty
    }

    /// 解析 SRT 格式时间字符串（如 00:00:01,280）
    public static func parseSRTTimeString(_ timeString: String) -> TimeInterval {
        // SRT 格式: 00:00:01,280
        let parts = timeString.components(separatedBy: ":")
        guard parts.count == 3 else { return 0 }
        let hours = Double(parts[0]) ?? 0
        let minutes = Double(parts[1]) ?? 0
        let secParts = parts[2].components(separatedBy: ",")
        let seconds = Double(secParts[0]) ?? 0
        let milliseconds = secParts.count > 1 ? (Double(secParts[1]) ?? 0) / 1000.0 : 0
        return hours * 3600 + minutes * 60 + seconds + milliseconds
    }

    /// 注册本地字体（仅注册一次）
    /// - Parameters:
    ///   - fontPath: 字体文件的本地路径
    ///   - fontName: 字体名称
    /// - Returns: 是否注册成功
    public static func registerLocalFontIfNeeded(fontPath: String, fontName: String) -> Bool {
        // 检查字体是否已注册
        if UIFont.familyNames.contains(fontName) {
            print("✅ 字体 \(fontName) 已注册，无需重复注册")
            return true
        }
        do {
            let fontUrl = URL(fileURLWithPath: fontPath)
            guard let fontDataProvider = CGDataProvider(url: fontUrl as CFURL),
                  let cgFont = CGFont(fontDataProvider) else {
                print("❌ 本地字体加载失败: \(fontPath)")
                return false
            }
            var error: Unmanaged<CFError>?
            if !CTFontManagerRegisterGraphicsFont(cgFont, &error) {
                let errorDesc = error?.takeUnretainedValue().localizedDescription ?? "未知错误"
                print("❌ 本地字体注册失败: \(errorDesc)")
                return false
            }
            print("✅ 本地字体 \(fontName) 注册成功，路径: \(fontPath)")
            return true
        } catch {
            print("❌ 本地字体注册异常: \(error.localizedDescription)")
            return false
        }
    }
}

// MARK: - UIColor 扩展，支持 #RRGGBB 颜色字符串
extension UIColor {
    convenience init(fromHexString: String) {
        var cString = fromHexString.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if cString.hasPrefix("#") {
            cString.removeFirst()
        }
        if cString.count != 6 {
            self.init(white: 1.0, alpha: 1.0)
            return
        }
        var rgbValue: UInt64 = 0
        Scanner(string: cString).scanHexInt64(&rgbValue)
        self.init(
            red: CGFloat((rgbValue & 0xFF0000) >> 16) / 255.0,
            green: CGFloat((rgbValue & 0x00FF00) >> 8) / 255.0,
            blue: CGFloat(rgbValue & 0x0000FF) / 255.0,
            alpha: 1.0
        )
    }
}