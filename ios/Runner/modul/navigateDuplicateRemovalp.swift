import UIKit
import Flutter
import AVFoundation
import MetalPetal
import MetalKit
import ImageIO
import Darwin.Mach

// String 扩展，添加 JSON 字符串转字典的方法
extension String {
    func convertToDictionary() -> [String: Any]? {
        if let data = self.data(using: .utf8) {
            do {
                let json = try JSONSerialization.jsonObject(with: data, options: .allowFragments)
                return json as? [String: Any]
            } catch {
                print("❌ JSON 解析错误: \(error.localizedDescription)")
                return nil
            }
        }
        return nil
    }
}

/// 视频剪辑导航处理器 - 处理Flutter到原生页面的跳转逻辑
public class navigateDuplicateRemovalpHandler {

    // 添加全局任务表，保存所有正在运行的任务，key为taskId，value为任务句柄
    private static var taskMap: [String: TaskHandle] = [:]
    
    // 字幕有效性标志，供所有方法使用
    private static var hasValidSubtitles: Bool = false
    
    // 任务句柄类，包含取消标志
    class TaskHandle {
        var isCancelled = false
    }

    // 添加边框图片路径常量
    private static let borderImageName = "test.png"
    private static let gifImageName = "test1.gif"

    // GIF帧缓存
    private static var gifFrames: [MTIImage] = []
    private static var gifFrameDuration: TimeInterval = 0.1  // 默认帧间隔

    // 加载边框图片
    private static func loadBorderImage() -> MTIImage? {
        // 获取主 Bundle
        let mainBundle = Bundle.main
        print("📦 主Bundle路径: \(mainBundle.bundlePath)")

        // 尝试不同的方式获取图片路径
        let imagePaths = [
            // 方式1: 直接在 Module/Flutter/image 目录下查找
            mainBundle.path(forResource: borderImageName, ofType: nil, inDirectory: "Module/Flutter/image"),

            // 方式2: 在 Flutter/image 目录下查找
            mainBundle.path(forResource: borderImageName, ofType: nil, inDirectory: "Flutter/image"),

            // 方式3: 直接查找图片
            mainBundle.path(forResource: "test", ofType: "png"),

            // 方式4: 在当前 Bundle 目录下查找
            Bundle(for: navigateDuplicateRemovalpHandler.self).path(forResource: borderImageName, ofType: nil)
        ]

        // 打印所有尝试的路径
        print("🔍 尝试加载图片的路径:")
        for (index, path) in imagePaths.enumerated() {
            print("  方式\(index + 1): \(path ?? "路径不存在")")
        }

        // 遍历所有可能的路径
        for (index, path) in imagePaths.enumerated() {
            if let imagePath = path {
                print("📸 尝试从路径加载图片 (方式\(index + 1)): \(imagePath)")
                if FileManager.default.fileExists(atPath: imagePath) {
                    if let image = UIImage(contentsOfFile: imagePath) {
                        print("✅ 成功加载图片 (方式\(index + 1))")
                        return MTIImage(__cgImage: image.cgImage!, options: [.SRGB: false], isOpaque: false)
                    } else {
                        print("❌ 文件存在但无法创建 UIImage: \(imagePath)")
                    }
                } else {
                    print("❌ 文件不存在: \(imagePath)")
                }
            }
        }

        // 如果所有方式都失败了，尝试列出 Bundle 中的资源
        print("\n📝 Bundle 中的资源列表:")
        if let resources = try? FileManager.default.contentsOfDirectory(atPath: mainBundle.bundlePath) {
            for resource in resources.prefix(10) { // 只打印前10个资源
                print("  - \(resource)")
            }
            if resources.count > 10 {
                print("  ... 等\(resources.count - 10)个资源")
            }
        }

        print("❌ 所有加载图片的尝试都失败了")
        return nil
    }

    // 加载GIF动画帧
    private static func loadGifFrames() -> [MTIImage] {
        if !gifFrames.isEmpty {
            return gifFrames  // 如果已经加载过，直接返回缓存
        }

        // 尝试不同的路径加载GIF
        let gifPaths = [
            Bundle.main.path(forResource: gifImageName, ofType: nil, inDirectory: "Module/Flutter/image"),
            Bundle.main.path(forResource: gifImageName, ofType: nil, inDirectory: "Flutter/image"),
            Bundle.main.path(forResource: "test1", ofType: "gif"),
            Bundle(for: navigateDuplicateRemovalpHandler.self).path(forResource: gifImageName, ofType: nil)
        ]

        for (index, path) in gifPaths.enumerated() {
            if let gifPath = path, FileManager.default.fileExists(atPath: gifPath) {
                print("🎬 尝试从路径加载GIF (方式\(index + 1)): \(gifPath)")

                guard let gifData = NSData(contentsOfFile: gifPath),
                      let source = CGImageSourceCreateWithData(gifData, nil) else {
                    print("❌ 无法创建CGImageSource")
                    continue
                }

                let frameCount = CGImageSourceGetCount(source)
                print("🎬 GIF总帧数: \(frameCount)")

                var frames: [MTIImage] = []
                var totalDuration: TimeInterval = 0

                for i in 0..<frameCount {
                    if let cgImage = CGImageSourceCreateImageAtIndex(source, i, nil) {
                        let mtiImage = MTIImage(__cgImage: cgImage, options: [.SRGB: false], isOpaque: false)
                        frames.append(mtiImage)

                        // 获取帧的持续时间
                        if let properties = CGImageSourceCopyPropertiesAtIndex(source, i, nil) as? [String: Any],
                           let gifProperties = properties[kCGImagePropertyGIFDictionary as String] as? [String: Any] {
                            let frameDuration = gifProperties[kCGImagePropertyGIFDelayTime as String] as? TimeInterval ?? 0.1
                            totalDuration += frameDuration
                        }
                    }
                }

                if !frames.isEmpty {
                    gifFrames = frames
                    gifFrameDuration = totalDuration / Double(frameCount)  // 平均帧间隔
                    print("✅ 成功加载GIF: \(frames.count)帧，平均帧间隔: \(String(format: "%.3f", gifFrameDuration))秒")
                    return frames
                }
            }
        }

        print("❌ 无法加载GIF动画")
        return []
    }

    // 获取当前帧的GIF图像
    private static func getCurrentGifFrame(frameIndex: Int) -> MTIImage? {
        let frames = loadGifFrames()
        guard !frames.isEmpty else { return nil }

        // 计算GIF动画的循环
        let gifFrameRate = 1.0 / gifFrameDuration  // GIF的帧率
        let videoFrameRate = 30.0  // 视频帧率
        let gifFrameIndex = Int((Double(frameIndex) / videoFrameRate) * gifFrameRate) % frames.count

        return frames[gifFrameIndex]
    }


    // 这个是关闭任务的方法
    public static func cancelDuplicateRemovalp(call: FlutterMethodCall, result: @escaping FlutterResult) {
         guard let args = call.arguments as? [String: String],
              let taskId = args["taskId"]
              else {
                 result(FlutterError(code: "BAD_ARGS", message: "参数错误", details: nil))
                 return
         }
         print("taskId---->\(taskId)")
         // 通过taskId查找任务句柄并设置取消标志
         if let taskHandle = taskMap[taskId] {
             taskHandle.isCancelled = true
             print("✅ 已请求取消任务 \(taskId)")
             // 这里不立即回调result，等任务检测到取消后回调
             result(nil)
         } else {
             print("⚠️ 未找到任务 \(taskId)")
             result(FlutterError(code: "NOT_FOUND", message: "未找到对应任务", details: nil))
         }
    }


    public static func Removalp(call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let args = call.arguments as? [String: String],
              let bgPath = args["bgPath"],
              let outputPath = args["outputPath"],
              let subtitle = args["subtitle"],
              let selectedRemovalp = args["selectedRemovalp"],
              let taskId = args["taskId"],
              let localWatermarkPath = args["localWatermarkPath"]
              else {
                  result(FlutterError(code: "BAD_ARGS", message: "参数错误", details: nil))
                  return
        }

        print("✅ 打印selectedRemovalp: \(selectedRemovalp)")
        print("✅ taskId: \(taskId)")

        // 注册任务到全局任务表
        let taskHandle = TaskHandle()
        taskMap[taskId] = taskHandle

        // 解析selectedRemovalp为数组
        var effectList: [[String: Any]] = []
        if let data = selectedRemovalp.data(using: .utf8) {
            do {
                if let arr = try JSONSerialization.jsonObject(with: data, options: []) as? [[String: Any]] {
                    effectList = arr
                }
            } catch {
                print("❌ selectedRemovalp解析失败: \(error)")
            }
        }

        // 定义各特效资源路径变量
        var pipFgPath: String = ""
        var lutPath: String? = nil
        var gifPath: String? = nil
        var musicPath: String? = nil
        var borderPath: String? = nil
        var needFrameDrop = false
        var needSweepLight = false

        // 遍历effectList，按name分配资源
        for effect in effectList {
            guard let name = effect["name"] as? String else { continue }
            let localUrl = (effect["localUrl"] as? String) ?? ""
            switch name {
            case "画中画":
                if !localUrl.isEmpty { pipFgPath = localUrl }
            case "滤镜":
                if !localUrl.isEmpty { lutPath = localUrl }
            case "贴纸":
                if !localUrl.isEmpty { gifPath = localUrl }
            case "音乐":
                if !localUrl.isEmpty { musicPath = localUrl }
            case "边框":
                if !localUrl.isEmpty { borderPath = localUrl }
            case "抽帧":
                needFrameDrop = true
            case "扫光":
                needSweepLight = true
            default:
                break
            }
        }

        print("当前是否开启画中画\(pipFgPath)")
        print("当前是否开启滤镜\(lutPath)")
        print("当前是否开启贴纸\(gifPath)")
        print("当前是否开启音乐\(musicPath)")
        print("当前是否开启边框\(borderPath)")
        print("当前是否开启抽帧\(needFrameDrop)")
        print("当前是否开启扫光\(needSweepLight)")

        // 重置字幕有效性标志
        navigateDuplicateRemovalpHandler.hasValidSubtitles = false
        
        // 解析subtitle
        // 首先检查subtitle是否为空字符串或"[]"
        if let subtitleStr = subtitle as? String, !subtitleStr.isEmpty && subtitleStr != "[]" {
            if let subtitleDict = subtitleStr.convertToDictionary() {
                // 检查字幕数组是否为空
                if let subtitles = subtitleDict["subtitles"] as? [Any], !subtitles.isEmpty {
                    // 只有在有有效字幕时才设置字体和字幕数据
                    if let fontDefault = subtitleDict["font_default"] as? Any {
                        subtitleWriting.font_default = fontDefault
                    }
                    subtitleWriting.subtitles = subtitles
                    navigateDuplicateRemovalpHandler.hasValidSubtitles = true
                    print("✅ 成功解析字幕数据，字幕数量: \(subtitles.count)")
                    print("subtitles---\(subtitles)")
                    
                    // 解析字幕数据
                    let subtitleSuccess = subtitleWriting.parseFlutterSubtitles()
                    if subtitleSuccess {
                        print("✅ Flutter字幕数据解析成功")
                    } else {
                        print("⚠️ Flutter字幕数据解析失败，将继续处理视频（无字幕）")
                        navigateDuplicateRemovalpHandler.hasValidSubtitles = false
                    }
                } else {
                    print("⚠️ 字幕数组为空或未找到subtitles字段，跳过字幕生成")
                }
            } else {
                print("❌ subtitle 字符串转字典失败")
            }
        } else {
            if subtitle as? String == "[]" {
                print("⚠️ subtitle 是空数组，跳过字幕处理")
            } else {
                print("⚠️ subtitle 为空或格式错误，跳过字幕处理")
            }
        }

        // 加载边框图片（如果有）
        var borderImage: MTIImage? = nil
        if let borderPath = borderPath, !borderPath.isEmpty {
            do {
                print("准备加载边框图片: \(borderPath)") // 新增日志，打印路径
                if FileManager.default.fileExists(atPath: borderPath), let image = UIImage(contentsOfFile: borderPath) {
                    print("✅ 实际加载到的图片尺寸: \(image.size)") // 新增日志，打印图片尺寸
                    borderImage = MTIImage(__cgImage: image.cgImage!, options: [.SRGB: false], isOpaque: false)
                    print("✅ 成功加载边框图片: \(borderPath)")
                } else {
                    print("❌ 边框图片文件不存在或无法加载: \(borderPath)")
                }
            } catch {
                print("❌ 加载边框图片异常: \(error)")
            }
        }

        // 加载去水印图片（如果有）
        var watermarkImage: MTIImage? = nil
        if !localWatermarkPath.isEmpty {
            do {
                print("准备加载去水印图片: \(localWatermarkPath)")
                if FileManager.default.fileExists(atPath: localWatermarkPath), let image = UIImage(contentsOfFile: localWatermarkPath) {
                    print("✅ 实际加载到的去水印图片尺寸: \(image.size)")
                    watermarkImage = MTIImage(__cgImage: image.cgImage!, options: [.SRGB: false], isOpaque: false)
                    print("✅ 成功加载去水印图片: \(localWatermarkPath)")
                } else {
                    print("❌ 去水印图片文件不存在或无法加载: \(localWatermarkPath)")
                }
            } catch {
                print("❌ 加载去水印图片异常: \(error)")
            }
        }

        // 加载GIF贴纸（如果有）
        var gifFrames: [MTIImage] = []
        if let gifPath = gifPath, !gifPath.isEmpty {
            do {
                if FileManager.default.fileExists(atPath: gifPath), let gifData = NSData(contentsOfFile: gifPath), let source = CGImageSourceCreateWithData(gifData, nil) {
                    let frameCount = CGImageSourceGetCount(source)
                    for i in 0..<frameCount {
                        if let cgImage = CGImageSourceCreateImageAtIndex(source, i, nil) {
                            let mtiImage = MTIImage(__cgImage: cgImage, options: [.SRGB: false], isOpaque: false)
                            gifFrames.append(mtiImage)
                        }
                    }
                    print("✅ 成功加载GIF贴纸: \(gifPath)，帧数: \(gifFrames.count)")
                } else {
                    print("❌ GIF贴纸文件不存在或无法加载: \(gifPath)")
                }
            } catch {
                print("❌ 加载GIF贴纸异常: \(error)")
            }
        }

        // 加载LUT滤镜（如果有）
        var lutName: String? = nil
        if let lutPath = lutPath, !lutPath.isEmpty {
            lutName = (lutPath as NSString).lastPathComponent.replacingOccurrences(of: ".cube", with: "")
            print("✅ 使用LUT滤镜: \(lutName ?? "") 路径: \(lutPath)")
        }

        // 画中画前景视频路径（如果有）
        let pipForegroundPath = pipFgPath
        print("✅ 画中画前景视频路径: \(pipForegroundPath)")

        // 音乐路径（如果有）
        if let musicPath = musicPath, !musicPath.isEmpty {
            print("✅ 使用音乐路径: \(musicPath)")
            // 这里可以集成音频合成逻辑
        }

        // 预加载边框图片（如果没有则跳过边框特效，继续流程）
        if borderImage == nil {
            print("⚠️ 未加载到边框图片，将跳过边框特效")
            // 这里不return，继续后续流程，pipVideoMetalPetal会收到nil参数
        }

        // 预加载GIF动画帧
        print("🎬 预加载GIF帧: \(gifFrames.count)帧")

        // 只处理视频，不处理音频，传递所有资源和特效参数
        self.pipVideoMetalPetal(
            bgPath: bgPath,
            fgPath: pipForegroundPath,
            outputPath: outputPath,
            borderImage: borderImage,
            lutPath: lutPath, // 新增传参
            gifFrames: gifFrames, // 新增传参
            watermarkImage: watermarkImage, // 新增去水印图片参数
            needFrameDrop: needFrameDrop, // 抽帧
            needSweepLight: needSweepLight, // 扫光
            taskId: taskId, // 传递taskId用于中断检测
            completion: { success, finalPath in
                // 任务完成后，从任务表移除，避免内存泄漏
                taskMap.removeValue(forKey: taskId)
                if success, let finalPath = finalPath {
                    result(finalPath)
                } else {
                    result(FlutterError(code: "PIP_FAILED", message: "合成失败", details: nil))
                }
            }
        )
    }

    // 创建进度条图像的方法 - 高效CPU绘制版本
    static func createProgressBarImage(progress: Float, size: CGSize) -> MTIImage? {
        // 验证输入尺寸
        guard size.width > 0 && size.height > 0 else {
            print("❌ 无效的画布尺寸: \(size)")
            return nil
        }

        // 进度条配置
        let progressBarHeight: CGFloat = 8.0
        let progressBarMargin: CGFloat = 40.0
        let progressBarY: CGFloat = 30.0  // 尝试使用小值让进度条在底部
        let backgroundWidth = size.width - 2 * progressBarMargin

//        print("📏 进度条配置: Y位置=\(progressBarY), 视频高度=\(size.height), 进度条高度=\(progressBarHeight)")

        // 使用最高效的CPU绘制
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)

        guard let context = CGContext(
            data: nil,
            width: Int(size.width),
            height: Int(size.height),
            bitsPerComponent: 8,
            bytesPerRow: Int(size.width) * 4,
            space: colorSpace,
            bitmapInfo: bitmapInfo.rawValue
        ) else {
            print("❌ 无法创建绘制上下文")
            return nil
        }

        // 清除背景为透明
        context.clear(CGRect(origin: .zero, size: size))

        // 绘制进度条背景
        context.setFillColor(red: 0, green: 0, blue: 0, alpha: 0.6)
        let backgroundRect = CGRect(
            x: progressBarMargin,
            y: progressBarY,
            width: backgroundWidth,
            height: progressBarHeight
        )
        context.fill(backgroundRect)

        // 绘制进度条前景
        if progress > 0 {
            let progressWidth = max(2.0, backgroundWidth * CGFloat(progress))
            context.setFillColor(red: 1, green: 1, blue: 1, alpha: 0.9)
            let progressRect = CGRect(
                x: progressBarMargin,
                y: progressBarY,
                width: progressWidth,
                height: progressBarHeight
            )
            context.fill(progressRect)
        }

        // 创建CGImage
        guard let cgImage = context.makeImage() else {
            print("❌ 无法创建CGImage")
            return nil
        }

        // 转换为MTIImage
        let mtiImage = MTIImage(__cgImage: cgImage, options: [.SRGB: false], isOpaque: false)
        return mtiImage
    }


    // 备用视频处理函数（不使用自定义音频）
    // 已废弃：彻底移除音频相关的备用处理函数
    // private static func continueVideoProcessingWithoutCustomAudio(...) { ... }


    static func pipVideoMetalPetal(bgPath: String, fgPath: String, outputPath: String, borderImage: MTIImage?, lutPath: String?, gifFrames: [MTIImage], watermarkImage: MTIImage?, needFrameDrop: Bool, needSweepLight: Bool, taskId: String, completion: @escaping (Bool, String?) -> Void) {
        print("🎬 开始MetalPetal视频合成（带边框效果，无音频）")
        print("背景视频路径: \(bgPath)")
        print("前景视频路径: \(fgPath)")
        print("输出路径: \(outputPath)")
        print("边框图片尺寸: \(borderImage?.size ?? CGSize.zero)")

        // 1. 初始化 MetalPetal 上下文
        guard let device = MTLCreateSystemDefaultDevice() else {
          print("❌ 无法创建Metal设备")
          completion(false, nil)
          return
        }

        let context: MTIContext
        do {
          context = try MTIContext(device: device)
          print("✅ MetalPetal上下文创建成功")
        } catch {
          print("❌ MetalPetal上下文创建失败: \(error)")
          completion(false, nil)
          return
        }

        // 2. 加载前景和背景视频
        // 使用PipVideoHandler封装前景视频相关操作
        let backgroundURL = URL(fileURLWithPath: bgPath)
        let backgroundAsset = AVAsset(url: backgroundURL)

        // 获取背景轨道
        guard let bgTrack = backgroundAsset.tracks(withMediaType: .video).first else {
          print("❌ 无法获取背景视频轨道")
          completion(false, nil)
          return
        }

        // 新增：判断前景视频路径是否为空
        let isFgPathEmpty = fgPath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        var fgContext: PipVideoHandler.ForegroundContext? = nil
        var foregroundAsset: AVAsset? = nil
        var fgTrack: AVAssetTrack? = nil
        var foregroundReader: AVAssetReader? = nil
        var fgOutput: AVAssetReaderTrackOutput? = nil
        var foregroundDuration: Double = 0
        var fgSize: CGSize = .zero
        let pixelFormatSettings = [
          kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA)
        ]
        if !isFgPathEmpty {
            do {
                fgContext = try PipVideoHandler.createForegroundContext(fgPath: fgPath, pixelFormatSettings: pixelFormatSettings)
                foregroundAsset = fgContext?.asset
                fgTrack = fgContext?.track
                foregroundReader = fgContext?.reader
                fgOutput = fgContext?.output
                foregroundDuration = fgContext?.duration ?? 0
                fgSize = fgContext?.size ?? .zero
            } catch {
                print("❌ 无法获取前景视频轨道: \(error)")
                completion(false, nil)
                return
            }
        } else {
            print("⚠️ 前景视频路径为空，跳过画中画效果，仅处理背景视频和其他特效")
        }

        // 背景相关
        let videoDuration = CMTimeGetSeconds(backgroundAsset.duration)  // 以背景视频时长为准
        let bgSize = bgTrack.naturalSize.applying(bgTrack.preferredTransform)
        let frameRate: Double = 30.0
        let totalFrames = Int(videoDuration * frameRate)
        let foregroundTotalFrames = Int(foregroundDuration * frameRate)

        // 变速配置 - 1.25倍速处理
        let speedMultiplier: Double = 1
        let finalVideoDuration = videoDuration / speedMultiplier  // 最终视频时长

        // 抽帧配置 - 智能随机抽帧以减少文件大小
        let frameDropRate: Float = 0.01  // 抽帧率15%，即随机丢弃15%的帧（可调整：0.1=10% 轻度抽帧，0.2=20% 重度抽帧）
        let minFrameInterval = 3  // 最小帧间隔，避免连续丢帧造成卡顿（保证视频流畅度）
        var lastDroppedFrame = -minFrameInterval  // 上次丢帧的位置
        var totalDroppedFrames = 0  // 累计丢帧数量

        // 3. 创建输出配置 - 强制输出为1080x1920
        let outputSize = CGSize(width: 1080, height: 1920) // 🎯 强制输出尺寸
        print("🎯 输出策略变更：强制输出为1080x1920")
        print("  原背景视频尺寸: \(abs(bgSize.width)) x \(abs(bgSize.height))")
        print("  新输出尺寸: \(outputSize.width) x \(outputSize.height)")

        let videoSettings: [String: Any] = [
          AVVideoCodecKey: AVVideoCodecType.h264,
          AVVideoWidthKey: Int(outputSize.width),
          AVVideoHeightKey: Int(outputSize.height),
          AVVideoCompressionPropertiesKey: [
            AVVideoAverageBitRateKey: 5000000
          ]
        ]

        let outputURL = URL(fileURLWithPath: outputPath)

        // 删除已存在的文件
        if FileManager.default.fileExists(atPath: outputPath) {
          try? FileManager.default.removeItem(at: outputURL)
          print("删除已存在的输出文件")
        }

        let writer: AVAssetWriter
        do {
          writer = try AVAssetWriter(outputURL: outputURL, fileType: .mp4)
          print("✅ AVAssetWriter创建成功")
        } catch {
          print("❌ AVAssetWriter创建失败: \(error)")
          completion(false, nil)
          return
        }

        let writerInput = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
        writerInput.expectsMediaDataInRealTime = false
        print("[调试] 只添加视频输入，不添加音频输入")
        writer.add(writerInput)

        let adaptor = AVAssetWriterInputPixelBufferAdaptor(
          assetWriterInput: writerInput,
          sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA),
            kCVPixelBufferWidthKey as String: Int(outputSize.width),
            kCVPixelBufferHeightKey as String: Int(outputSize.height),
            kCVPixelBufferMetalCompatibilityKey as String: true
          ]
        )

        // 4. 创建AVAssetReader - 支持前景视频循环播放
        var backgroundReader: AVAssetReader
        var bgOutput: AVAssetReaderTrackOutput

        do {
          backgroundReader = try AVAssetReader(asset: backgroundAsset)
          print("✅ AVAssetReader创建成功")
        } catch {
          print("❌ AVAssetReader创建失败: \(error)")
          completion(false, nil)
          return
        }
        bgOutput = AVAssetReaderTrackOutput(track: bgTrack, outputSettings: pixelFormatSettings)
        bgOutput.alwaysCopiesSampleData = false
        backgroundReader.add(bgOutput)

        // 5. 开始读取和写入
        guard writer.startWriting() else {
          print("❌ 无法开始写入: \(writer.error?.localizedDescription ?? "未知错误")")
          completion(false, nil)
          return
        }

        writer.startSession(atSourceTime: .zero)
        print("✅ 开始写入会话")

        // 启动读取器
        // 修复1：前景reader为空时，startReading() ?? true，保证流程继续
        guard (foregroundReader?.startReading() ?? true) && backgroundReader.startReading() else {
            print("❌ 无法开始读取视频")
            completion(false, nil)
            return
        }

        print("✅ 开始读取视频")

        // 关键：主动启动帧处理循环
        // 先声明主流程变量，保证作用域
        var frameCount = 0
        var outputFrameCount = 0  // 实际输出的帧数（扣除抽帧）
        let frameDuration = CMTime(value: 1, timescale: 30) // 30fps
        var currentSweepDirection = Int.random(in: 0...3)
        var lastCycleIndex = -1
        var lastProcessTime = Date()
        let maxProcessTimeout: TimeInterval = 10.0  // 10秒超时
        let maxWriterWaitCount = 300  // 最大等待次数（3秒）
        // 获取当前字幕有效性状态
        let hasValidSubtitlesForProcessing = navigateDuplicateRemovalpHandler.hasValidSubtitles
        let needForegroundLoop = videoDuration > foregroundDuration
        let sweepCycleDuration = 150  // 5秒 = 150帧 (30fps)
        let sweepAnimationDuration = 30  // 1秒 = 30帧，扫光动画持续时间
        let sweepDirectionNames = ["左到右", "右到左", "上到下", "下到上"]
        let videoProcessingQueue = DispatchQueue(label: "video.processing", qos: .userInitiated)
        var writerNotReadyCount = 0  // 记录writer不ready的次数
        processNextFrame()

        // 前景视频是否需要循环播放
        // 扫光动画配置 - 每5秒重复一次，每次扫光持续1秒
        // 前景视频循环播放控制变量

        // 🎯 防卡死机制：记录最后处理时间
        // 记录当前扫光周期和方向
        // var currentSweepDirection = Int.random(in: 0...3)
        // var lastCycleIndex = -1

        // 6. 处理帧的函数
        func processNextFrame() {
          print("[调试] 进入processNextFrame，frameCount=\(frameCount)")
          videoProcessingQueue.async {
            // 检查任务是否被取消
            if let taskHandle = navigateDuplicateRemovalpHandler.taskMap[taskId], taskHandle.isCancelled {
                print("❌ 任务 \(taskId) 被取消，终止处理")
                // 清理资源、回调失败
                completion(false, nil)
                return
            }

            // 🎯 防卡死检查：检查是否超时
            let currentTime = Date()
            if currentTime.timeIntervalSince(lastProcessTime) > maxProcessTimeout {
              print("❌ 处理超时！超过\(maxProcessTimeout)秒没有进展，强制结束")
              print("📊 超时时状态: 帧\(frameCount), 输出帧\(outputFrameCount)")
              print("📊 背景reader: \(backgroundReader.status.rawValue), 前景reader: \(foregroundReader?.status.rawValue ?? -1)")
              DispatchQueue.main.async {
                completion(false, nil)
              }
              return
            }

            // 🎯 添加超时保护：避免writer长时间不ready
            guard writerInput.isReadyForMoreMediaData else {
              writerNotReadyCount += 1

              // 🔍 详细检查writer状态
              if writerNotReadyCount % 50 == 0 {
                print("🔍 Writer状态详情 (第\(writerNotReadyCount)次等待):")
                print("  - Writer状态: \(writer.status.rawValue)")
                print("  - Writer错误: \(writer.error?.localizedDescription ?? "无")")
                print("  - 当前帧: \(frameCount), 输出帧: \(outputFrameCount)")
                print("  - 视频Writer ready: \(writerInput.isReadyForMoreMediaData)")

                // 检查磁盘空间
                if let outputURL = URL(string: outputPath) {
                  do {
                    let resourceValues = try outputURL.resourceValues(forKeys: [.volumeAvailableCapacityKey])
                    if let capacity = resourceValues.volumeAvailableCapacity {
                      print("  - 可用磁盘空间: \(capacity / 1024 / 1024)MB")
                    }
                  } catch {
                    print("  - 无法检查磁盘空间: \(error)")
                  }
                }

                // 🔍 内存使用情况检查
                var memoryInfo = mach_task_basic_info()
                var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size)/4
                let kerr: kern_return_t = withUnsafeMutablePointer(to: &memoryInfo) {
                  $0.withMemoryRebound(to: integer_t.self, capacity: 1) {
                    task_info(mach_task_self_,
                             task_flavor_t(MACH_TASK_BASIC_INFO),
                             $0,
                             &count)
                  }
                }
                if kerr == KERN_SUCCESS {
                  let usedMemory = memoryInfo.resident_size / 1024 / 1024
                  print("  - 当前内存使用: \(usedMemory)MB")
                }

                // 🔍 检查reader状态
                print("  - 背景reader状态: \(backgroundReader.status.rawValue)")
                print("  - 前景reader状态: \(foregroundReader?.status.rawValue ?? -1)")
              }

              if writerNotReadyCount >= maxWriterWaitCount {
                print("❌ Writer长时间不ready，尝试强制完成处理 (等待了\(writerNotReadyCount)次)")
                print("📊 强制完成时状态:")
                print("  - 已处理帧数: \(frameCount)")
                print("  - 已输出帧数: \(outputFrameCount)")
                print("  - Writer状态: \(writer.status.rawValue)")

                // 🎯 尝试强制完成而不是直接失败
                writerInput.markAsFinished()
                writer.finishWriting {
                  DispatchQueue.main.async {
                    let success = writer.status == .completed
                    if success {
                      let actualFinalTime = speedMultiplier == 1.0 ? Double(outputFrameCount) / 30.0 : Double(outputFrameCount) / 30.0 / speedMultiplier
                      let finalDropRate = Float(totalDroppedFrames) / Float(frameCount) * 100
                      print("⚠️ 强制完成视频合成！输出路径: \(outputURL.path)")
                      print("⭐ 强制完成 - 背景视频时长: \(String(format: "%.2f", videoDuration))秒, 实际输出时长: \(String(format: "%.2f", actualFinalTime))秒")
                      print("🎯 抽帧统计 - 总处理帧数: \(frameCount), 输出帧数: \(outputFrameCount), 丢弃帧数: \(totalDroppedFrames), 最终抽帧率: \(String(format: "%.1f", finalDropRate))%")
                    } else {
                      print("❌ 强制完成失败: \(writer.error?.localizedDescription ?? "未知错误")")
                    }
                    completion(success, success ? outputURL.path : nil)
                  }
                }
                return
              }

              if writerNotReadyCount % 100 == 0 {
                print("⚠️ Writer不ready，等待中... (第\(writerNotReadyCount)次, 当前帧: \(frameCount))")
              }

              // 如果writer还没准备好，等待一段时间后重试
              DispatchQueue.main.asyncAfter(deadline: .now() + 0.01) {
                processNextFrame()
              }
              return
            }

            // Writer ready了，重置计数器
            writerNotReadyCount = 0

            // 🎯 修复：严格以背景视频为主导，背景视频结束就立即结束整个处理
            // 🔍 增强调试：详细检查背景视频状态
            let bgStatus = backgroundReader.status
            let fgStatusDesc: String
            if let fgReader = foregroundReader {
                fgStatusDesc = "\(fgReader.status.rawValue)"
            } else {
                fgStatusDesc = "无前景视频"
            }
            print("🔍 状态检查 - 帧\(frameCount): 背景(\(bgStatus.rawValue)) 前景(\(fgStatusDesc))")

            guard bgStatus == .reading else {
              print("⭐ 背景视频读取结束，立即完成视频处理 - 状态: \(bgStatus.rawValue)")
              print("📊 最终统计: 处理帧数\(frameCount), 输出帧数\(outputFrameCount), 背景状态\(bgStatus.rawValue), 前景状态\(fgStatusDesc)")

              if bgStatus == .failed {
                print("❌ 背景reader错误: \(backgroundReader.error?.localizedDescription ?? "未知错误")")
                DispatchQueue.main.async {
                  completion(false, nil)
                }
              } else {
                // 背景视频正常结束，立即完成视频合成
                print("✅ 背景视频正常结束，完成视频合成")
                writerInput.markAsFinished()
                // audioWriterInput?.markAsFinished() // 删除所有 audioWriterInput?.markAsFinished() 相关行
                writer.finishWriting {
                  DispatchQueue.main.async {
                    let success = writer.status == .completed
                    if success {
                      let actualFinalTime = speedMultiplier == 1.0 ? Double(outputFrameCount) / 30.0 : Double(outputFrameCount) / 30.0 / speedMultiplier
                      let finalDropRate = Float(totalDroppedFrames) / Float(frameCount) * 100
                      print("✅ 视频合成完成！输出路径: \(outputURL.path)")
                      if speedMultiplier == 1.0 {
                        print("⭐ 1倍速处理完成 - 背景视频时长: \(String(format: "%.2f", videoDuration))秒, 实际输出时长: \(String(format: "%.2f", actualFinalTime))秒")
                      } else {
                        print("🚀 变速处理完成 - 背景视频时长: \(String(format: "%.2f", videoDuration))秒, 实际输出时长: \(String(format: "%.2f", actualFinalTime))秒, 加速比: \(String(format: "%.2f", speedMultiplier))x")
                      }
                      print("🎯 抽帧统计 - 总处理帧数: \(frameCount), 输出帧数: \(outputFrameCount), 丢弃帧数: \(totalDroppedFrames), 最终抽帧率: \(String(format: "%.1f", finalDropRate))%")
                    } else {
                      print("❌ 视频合成失败: \(writer.error?.localizedDescription ?? "未知错误")")
                    }
                    completion(success, success ? outputURL.path : nil)
                  }
                }
              }
              return
            }

            // 修复：只有在前景reader存在时才判断其状态，否则直接跳过前景reader相关流程，继续处理背景帧
            if let fgReader = foregroundReader {
                if fgReader.status != .reading {
                    if fgReader.status == .completed && needForegroundLoop && frameCount < totalFrames {
                        // 修复2：安全解包fgContext再传递
                        if var fgContextUnwrapped = fgContext {
                            do {
                                try PipVideoHandler.recreateReader(context: &fgContextUnwrapped, pixelFormatSettings: pixelFormatSettings)
                                fgContext = fgContextUnwrapped
                                foregroundReader = fgContext?.reader
                                fgOutput = fgContext?.output
                                guard foregroundReader?.startReading() ?? false else {
                                    print("❌ 重新启动前景reader失败")
                                    DispatchQueue.main.async {
                                        completion(false, nil)
                                    }
                                    return
                                }
                            } catch {
                                print("❌ 创建前景reader循环失败: \(error)")
                                DispatchQueue.main.async {
                                    completion(false, nil)
                                }
                                return
                            }
                        } else {
                            print("❌ fgContext为空，无法循环前景视频")
                            DispatchQueue.main.async {
                                completion(false, nil)
                            }
                            return
                        }
                    } else if frameCount >= totalFrames {
                        print("📱 已达到总帧数限制，停止前景视频循环")
                        writerInput.markAsFinished()
                        // audioWriterInput?.markAsFinished() // 删除所有 audioWriterInput?.markAsFinished() 相关行
                        writer.finishWriting {
                          DispatchQueue.main.async {
                            let success = writer.status == .completed
                            if success {
                              let actualFinalTime = speedMultiplier == 1.0 ? Double(outputFrameCount) / 30.0 : Double(outputFrameCount) / 30.0 / speedMultiplier
                              let finalDropRate = Float(totalDroppedFrames) / Float(frameCount) * 100
                              print("✅ 视频合成完成！输出路径: \(outputURL.path)")
                              if speedMultiplier == 1.0 {
                                print("⭐ 1倍速处理完成 - 背景视频时长: \(String(format: "%.2f", videoDuration))秒, 实际输出时长: \(String(format: "%.2f", actualFinalTime))秒")
                              } else {
                                print("🚀 变速处理完成 - 背景视频时长: \(String(format: "%.2f", videoDuration))秒, 实际输出时长: \(String(format: "%.2f", actualFinalTime))秒, 加速比: \(String(format: "%.2f", speedMultiplier))x")
                              }
                              print("🎯 抽帧统计 - 总处理帧数: \(frameCount), 输出帧数: \(outputFrameCount), 丢弃帧数: \(totalDroppedFrames), 最终抽帧率: \(String(format: "%.1f", finalDropRate))%")
                            } else {
                              print("❌ 视频合成失败: \(writer.error?.localizedDescription ?? "未知错误")")
                            }
                            completion(success, success ? outputURL.path : nil)
                          }
                        }
                        return
                    } else {
                        print("❌ 前景reader状态异常: \(fgReader.status.rawValue)")
                        if fgReader.status == .failed {
                            print("❌ 前景reader错误: \(fgReader.error?.localizedDescription ?? "未知错误")")
                        }
                        DispatchQueue.main.async {
                            completion(false, nil)
                        }
                        return
                    }
                }
            }
            // 如果没有前景reader，直接跳过前景相关判断，继续处理背景帧

            autoreleasepool {
              // 检查是否已经达到背景视频的总帧数限制
              if frameCount >= totalFrames {
                print("📱 已达到背景视频总帧数限制(\(totalFrames)帧)，完成处理，实际处理: \(frameCount)帧")
                writerInput.markAsFinished()
                // audioWriterInput?.markAsFinished() // 删除所有 audioWriterInput?.markAsFinished() 相关行

                writer.finishWriting {
                  DispatchQueue.main.async {
                    let success = writer.status == .completed
                    if success {
                      let actualFinalTime = speedMultiplier == 1.0 ? Double(outputFrameCount) / 30.0 : Double(outputFrameCount) / 30.0 / speedMultiplier
                      let finalDropRate = Float(totalDroppedFrames) / Float(frameCount) * 100
                      print("✅ 视频合成完成！输出路径: \(outputURL.path)")
                      if speedMultiplier == 1.0 {
                        print("⭐ 1倍速处理完成 - 背景视频时长: \(String(format: "%.2f", videoDuration))秒, 实际输出时长: \(String(format: "%.2f", actualFinalTime))秒")
                      } else {
                        print("🚀 变速处理完成 - 背景视频时长: \(String(format: "%.2f", videoDuration))秒, 实际输出时长: \(String(format: "%.2f", actualFinalTime))秒, 加速比: \(String(format: "%.2f", speedMultiplier))x")
                      }
                      print("🎯 抽帧统计 - 总处理帧数: \(frameCount), 输出帧数: \(outputFrameCount), 丢弃帧数: \(totalDroppedFrames), 最终抽帧率: \(String(format: "%.1f", finalDropRate))%")
                    } else {
                      print("❌ 视频合成失败: \(writer.error?.localizedDescription ?? "未知错误")")
                    }
                    completion(success, success ? outputURL.path : nil)
                  }
                }
                return
              }

              // 🔍 读取背景帧 - 以背景为主导，增加调试
              if frameCount % 30 == 0 || frameCount > 440 {  // 第440帧后每帧都打印
                print("🔍 准备读取背景帧\(frameCount), 背景reader状态: \(backgroundReader.status.rawValue)")
              }

              print("[调试] 尝试读取背景帧，frameCount=\(frameCount)")
              guard let backgroundSample = bgOutput.copyNextSampleBuffer() else {
                print("📱 背景视频copyNextSampleBuffer返回nil，读取完成，总计: \(frameCount)帧")
                print("📊 背景reader最终状态: \(backgroundReader.status.rawValue)")
                writerInput.markAsFinished()
                // audioWriterInput?.markAsFinished() // 删除所有 audioWriterInput?.markAsFinished() 相关行

                writer.finishWriting {
                  DispatchQueue.main.async {
                    let success = writer.status == .completed
                    if success {
                      let actualFinalTime = speedMultiplier == 1.0 ? Double(outputFrameCount) / 30.0 : Double(outputFrameCount) / 30.0 / speedMultiplier
                      let finalDropRate = Float(totalDroppedFrames) / Float(frameCount) * 100
                      print("✅ 视频合成完成！输出路径: \(outputURL.path)")
                      if speedMultiplier == 1.0 {
                        print("⭐ 1倍速处理完成 - 背景视频时长: \(String(format: "%.2f", videoDuration))秒, 实际输出时长: \(String(format: "%.2f", actualFinalTime))秒")
                      } else {
                        print("🚀 变速处理完成 - 背景视频时长: \(String(format: "%.2f", videoDuration))秒, 实际输出时长: \(String(format: "%.2f", actualFinalTime))秒, 加速比: \(String(format: "%.2f", speedMultiplier))x")
                      }
                      print("🎯 抽帧统计 - 总处理帧数: \(frameCount), 输出帧数: \(outputFrameCount), 丢弃帧数: \(totalDroppedFrames), 最终抽帧率: \(String(format: "%.1f", finalDropRate))%")
                    } else {
                      print("❌ 视频合成失败: \(writer.error?.localizedDescription ?? "未知错误")")
                    }
                    completion(success, success ? outputURL.path : nil)
                  }
                }
                return
              }

              // 🔍 检查背景pixelBuffer
              guard let backgroundPixelBuffer = CMSampleBufferGetImageBuffer(backgroundSample) else {
                print("❌ 背景视频无法获取ImageBuffer，帧\(frameCount)")
                DispatchQueue.main.async {
                  completion(false, nil)
                }
                return
              }

              if frameCount % 30 == 0 || frameCount > 440 {
                print("✅ 成功读取背景帧\(frameCount)")
              }

              // 🔍 读取前景帧，增加调试
              if frameCount % 30 == 0 || frameCount > 440 {
                print("🔍 尝试获取前景帧MTIImage，frameCount=\(frameCount)")
              }
              // 使用PipVideoHandler统一获取前景帧
              // 修复：安全解包fgContext，避免可选类型错误
              var foregroundImage: MTIImage? = nil
              var fgOk = true
              var fgLooped = false
              if var fgContextUnwrapped = fgContext {
                  // 用var解包，便于作为inout参数传递
                  let (img, ok, looped) = PipVideoHandler.nextForegroundImage(context: &fgContextUnwrapped, needLoop: needForegroundLoop, totalFrames: totalFrames, frameCount: frameCount, pixelFormatSettings: pixelFormatSettings)
                  foregroundImage = img
                  fgOk = ok
                  fgLooped = looped
              } else {
                  // 没有前景视频时，直接跳过，fgOk始终为true，表示流程继续
                  fgOk = true
                  fgLooped = false
                  foregroundImage = nil
              }
              if !fgOk {
                  if fgLooped {
                      // 已自动循环，递归处理下一帧
                      DispatchQueue.main.async { processNextFrame() }
                      return
                  } else {
                      print("📱 前景视频读取完成，已达到处理限制或不需要循环")
                      writerInput.markAsFinished()
                      writer.finishWriting {
                          DispatchQueue.main.async {
                              let success = writer.status == .completed
                              if success {
                                  let actualFinalTime = speedMultiplier == 1.0 ? Double(outputFrameCount) / 30.0 : Double(outputFrameCount) / 30.0 / speedMultiplier
                                  let finalDropRate = Float(totalDroppedFrames) / Float(frameCount) * 100
                                  print("✅ 视频合成完成！输出路径: \(outputURL.path)")
                                  if speedMultiplier == 1.0 {
                                      print("⭐ 1倍速处理完成 - 背景视频时长: \(String(format: "%.2f", videoDuration))秒, 实际输出时长: \(String(format: "%.2f", actualFinalTime))秒")
                                  } else {
                                      print("🚀 变速处理完成 - 背景视频时长: \(String(format: "%.2f", videoDuration))秒, 实际输出时长: \(String(format: "%.2f", actualFinalTime))秒, 加速比: \(String(format: "%.2f", speedMultiplier))x")
                                  }
                                  print("🎯 抽帧统计 - 总处理帧数: \(frameCount), 输出帧数: \(outputFrameCount), 丢弃帧数: \(totalDroppedFrames), 最终抽帧率: \(String(format: "%.1f", finalDropRate))%")
                              } else {
                                  print("❌ 视频合成失败: \(writer.error?.localizedDescription ?? "未知错误")")
                              }
                              completion(success, success ? outputURL.path : nil)
                          }
                      }
                      return
                  }
              }

              // <-----抽帧逻辑开始----->
              if (needFrameDrop) {  // 判断是否需要该特效
                  // 智能抽帧逻辑 - 随机丢弃帧以减少文件大小
                  let shouldDropFrame = {
                    // 检查是否满足最小帧间隔要求
                    guard frameCount - lastDroppedFrame >= minFrameInterval else {
                      return false  // 距离上次丢帧太近，不丢帧
                    }

                  // 随机判断是否丢帧
                    let randomValue = Float.random(in: 0...1)
                    return randomValue < frameDropRate
                  }()

                  if shouldDropFrame {
                    // 丢弃当前帧，不进行图像处理和输出
                    lastDroppedFrame = frameCount
                    totalDroppedFrames += 1
                    frameCount += 1

                    if frameCount % 90 == 0 {
                      print("🎯 抽帧: 丢弃第\(frameCount)帧，累计丢帧\(totalDroppedFrames)帧，抽帧率\(String(format: "%.1f", Float(totalDroppedFrames) / Float(frameCount) * 100))%")
                    }

                  // 跳过图像处理，继续下一帧
                    DispatchQueue.main.async {
                      processNextFrame()
                    }
                    return
                  }
              }
              // <-----抽帧逻辑结束----->


              if frameCount % 30 == 0 {
                print("处理第 \(frameCount) 帧 -> 输出第 \(outputFrameCount) 帧")

                // 打印当前时间（时分秒）
                let currentTime = Date()
                let timeFormatter = DateFormatter()
                timeFormatter.dateFormat = "HH:mm:ss"
                let timeString = timeFormatter.string(from: currentTime)
                print("📅 当前时间: \(timeString)")
              }

              do {
                // 创建MTIImage
                let backgroundImage = MTIImage(cvPixelBuffer: backgroundPixelBuffer, alphaType: .alphaIsOne)

                // 🎯 新策略：将背景和前景都缩放到边框尺寸

                // 缩放背景图像到边框尺寸
                let bgScaleX = outputSize.width / backgroundImage.size.width
                let bgScaleY = outputSize.height / backgroundImage.size.height
                let bgScale = max(bgScaleX, bgScaleY)  // 使用较大值确保填满，可能会裁剪

                let bgTransformFilter = MTITransformFilter()
                bgTransformFilter.transform = CATransform3DMakeScale(bgScale, bgScale, 1.0)
                bgTransformFilter.inputImage = backgroundImage

                guard let resizedBackground = bgTransformFilter.outputImage else {
                  print("❌ 背景图像缩放失败")
                    return
                  }

                // 缩放前景图像到边框尺寸
                let blendedVideo: MTIImage
                if !isFgPathEmpty, let fgImg = foregroundImage, let resizedForeground = PipVideoHandler.scaleForegroundImage(fgImg, to: outputSize) {
                    if frameCount % 90 == 0 {
                        print("🎯 视频缩放信息：")
                        print("  背景原尺寸: \(backgroundImage.size) -> 缩放比: \(bgScale)")
                        print("  前景原尺寸: \(fgImg.size) -> 目标尺寸: \(outputSize)")
                        print("  目标尺寸: \(outputSize)")
                    }
                    // 有前景视频时，正常混合
                    if let blended = PipVideoHandler.blendForeground(resizedForeground, background: resizedBackground, intensity: 0.04) {
                        blendedVideo = blended
                    } else {
                        print("❌ 视频混合失败，使用仅背景视频")
                        blendedVideo = resizedBackground
                    }
                } else {
                    // 没有前景视频，直接用背景视频
                    blendedVideo = resizedBackground
                    if frameCount % 90 == 0 {
                        print("⚠️ 当前无前景视频，直接输出背景视频")
                    }
                }

                // 🎨 优先应用LUT滤镜效果 - 在基础视频上先处理色彩
                var lutFilteredVideo = blendedVideo
                if let lutPath = lutPath, !lutPath.isEmpty {
                    // 使用本地路径加载LUT，透明度设为0.5
                    if let filteredImage = LUTFilterHandler.applyLUTFilterWithPath(to: blendedVideo, lutPath: lutPath, intensity: 0.5) {
                        lutFilteredVideo = filteredImage
                        if frameCount % 300 == 0 {
                            print("🎨 [路径] 优先应用LUT滤镜: \(lutPath)，透明度: 50%")
                        }
                    } else {
                        print("⚠️ LUT本地路径滤镜应用失败，使用原视频")
                    }
                }

                // 🎯 边框处理 - 保持原始尺寸和比例，不进行缩放，直接居中叠加
                let borderedImage: MTIImage
                // 边框合成逻辑，支持borderImage为nil
                if let borderImage = borderImage {
                    // 保持边框原始尺寸和比例，不缩放，直接居中叠加
                    let videoSize = outputSize
                    let borderSize = borderImage.size
                    let borderX = (videoSize.width - borderSize.width) / 2
                    let borderY = (videoSize.height - borderSize.height) / 2

                    // 使用MTIMultilayerCompositingFilter进行精确合成
                    let compositingFilter = MTIMultilayerCompositingFilter()
                    compositingFilter.inputBackgroundImage = lutFilteredVideo

                    // 创建边框图层，保持原始尺寸，居中
                    let borderLayer = MTILayer(
                        content: borderImage,
                        layoutUnit: .pixel,
                        position: CGPoint(x: borderX + borderSize.width/2, y: borderY + borderSize.height/2),
                        size: borderSize,
                        rotation: 0,
                        opacity: 1.0,
                        blendMode: .normal
                    )
                    compositingFilter.layers = [borderLayer]

                    guard let result = compositingFilter.outputImage else {
                        print("❌ 边框居中合成失败")
                        return
                    }
                    borderedImage = result
                    if frameCount % 90 == 0 {
                        print("✅ 边框已按原始尺寸居中叠加，无缩放")
                    }
                } else {
                    // 没有边框，直接用LUT滤镜后的视频
                    borderedImage = lutFilteredVideo
                    if frameCount % 90 == 0 {
                        print("⚠️ 无边框，直接输出LUT滤镜结果")
                    }
                }

                // 扫光效果处理，直接调用 SweepLightHandler
                var finalImage = SweepLightHandler.mixSweepLight(
                    borderedImage: borderedImage,
                    frameCount: frameCount,
                    lastCycleIndex: &lastCycleIndex,
                    currentSweepDirection: &currentSweepDirection,
                    sweepCycleDuration: sweepCycleDuration,
                    sweepAnimationDuration: sweepAnimationDuration,
                    sweepDirectionNames: sweepDirectionNames,
                    needSweepLight: needSweepLight
                )

                // 添加GIF动画到中央或直接覆盖
                if !gifFrames.isEmpty {
                    let gifFrameRate = 1.0 / gifFrameDuration
                    let videoFrameRate = 30.0
                    let gifFrameIndex = Int((Double(frameCount) / videoFrameRate) * gifFrameRate) % gifFrames.count
                    let currentGifFrame = gifFrames[gifFrameIndex]

                    // 计算GIF和视频尺寸
                    let videoSize = finalImage.size
                    let gifSize = currentGifFrame.size

                    // 如果GIF尺寸和输出尺寸一致，直接覆盖（左上角对齐，不缩放不居中）
                    if abs(gifSize.width - videoSize.width) < 1 && abs(gifSize.height - videoSize.height) < 1 {
                        // 使用MTIMultilayerCompositingFilter直接全屏覆盖
                        let compositingFilter = MTIMultilayerCompositingFilter()
                        compositingFilter.inputBackgroundImage = finalImage
                        let gifLayer = MTILayer(
                            content: currentGifFrame,
                            layoutUnit: .pixel,
                            position: CGPoint(x: gifSize.width/2, y: gifSize.height/2), // 左上角对齐
                            size: gifSize,
                            rotation: 0,
                            opacity: 1.0,
                            blendMode: .normal
                        )
                        compositingFilter.layers = [gifLayer]
                        if let compositedResult = compositingFilter.outputImage {
                            finalImage = compositedResult
                            if frameCount % 30 == 0 {
                                print("🌞 GIF全屏覆盖: 尺寸一致，直接覆盖。GIF尺寸: \(gifSize)，视频尺寸: \(videoSize)")
                            }
                        } else {
                            print("❌ MTIMultilayerCompositingFilter全屏覆盖失败")
                        }
                    } else {
                        // 原有逻辑：缩放并居中
                        // 设置GIF的显示大小（增大到30%）
                        let gifDisplayScale: CGFloat = 0.3  // GIF占视频宽度的30%
                        let targetGifWidth = videoSize.width * gifDisplayScale
                        let gifScale = targetGifWidth / gifSize.width

                        // 计算居中位置 - 使用更简单的居中计算
                        let scaledGifWidth = gifSize.width * gifScale
                        let scaledGifHeight = gifSize.height * gifScale
                        let gifX = (videoSize.width - scaledGifWidth) / 2
                        let gifY = (videoSize.height - scaledGifHeight) / 2

                        // 创建GIF变换 - 简化变换逻辑
                        let gifTransformFilter = MTITransformFilter()
                        let gifTransform = CATransform3DMakeScale(gifScale, gifScale, 1.0)
                        gifTransformFilter.transform = gifTransform
                        gifTransformFilter.inputImage = currentGifFrame

                        if let scaledGif = gifTransformFilter.outputImage {
                            // 使用MTIMultilayerCompositingFilter进行精确合成
                            let compositingFilter = MTIMultilayerCompositingFilter()
                            compositingFilter.inputBackgroundImage = finalImage

                            // 创建图层
                            let gifLayer = MTILayer(content: scaledGif,
                                                   layoutUnit: .pixel,
                                                   position: CGPoint(x: gifX + scaledGifWidth/2, y: gifY + scaledGifHeight/2),
                                                   size: CGSize(width: scaledGifWidth, height: scaledGifHeight),
                                                   rotation: 0,  // 不旋转
                                                   opacity: 1.0,
                                                   blendMode: .normal)
                            compositingFilter.layers = [gifLayer]

                            if let compositedResult = compositingFilter.outputImage {
                              finalImage = compositedResult

                              // 每30帧打印一次详细GIF状态
                              if frameCount % 30 == 0 {
                                let gifFrameIndex = Int((Double(frameCount) / 30.0) * (1.0 / gifFrameDuration)) % gifFrames.count
                                print("🌞 GIF详细状态:")
                                print("  当前帧: \(gifFrameIndex)/\(gifFrames.count)")
                                print("  视频尺寸: \(videoSize)")
                                print("  GIF原始尺寸: \(gifSize)")
                                print("  GIF缩放后尺寸: \(scaledGifWidth)x\(scaledGifHeight)")
                                print("  GIF位置: (\(gifX), \(gifY))")
                                print("  GIF中心点: (\(gifX + scaledGifWidth/2), \(gifY + scaledGifHeight/2))")
                                print("  缩放比例: \(gifScale)")
                                print("  透明度: 1.0")
                              }
                            } else {
                              print("❌ MTIMultilayerCompositingFilter合成失败")
                              // 回退到普通混合
                              let gifBlendFilter = MTIBlendFilter(blendMode: .normal)
                              gifBlendFilter.inputBackgroundImage = finalImage
                              gifBlendFilter.inputImage = scaledGif
                              gifBlendFilter.intensity = 1.0

                              if let blendResult = gifBlendFilter.outputImage {
                                finalImage = blendResult
                                print("✅ 使用BlendFilter合成成功")
                              } else {
                                print("❌ BlendFilter也失败了")
                              }
                            }
                        } else {
                          print("❌ GIF缩放失败")
                        }
                    }
                } else {
                    if frameCount % 100 == 0 {
                        print("⚠️ GIF帧数据为空，无法显示贴纸")
                    }
                }

                // 添加字幕到视频 - 在所有其他效果之后（高效缓存版本）
                // 只有在有有效字幕时才处理字幕
                if hasValidSubtitlesForProcessing {
                    let currentVideoTime = Double(frameCount) / 30.0  // 当前视频时间（秒）
                    let visibleSubtitles = subtitleWriting.getVisibleSubtitles(at: currentVideoTime)

                    // 每1800帧（60秒）清理一次字幕缓存
                    if frameCount % 1800 == 0 {
                      subtitleWriting.cleanSubtitleCache()
                    }

                    if !visibleSubtitles.isEmpty {
                      if let subtitleImage = subtitleWriting.getSubtitleImage(subtitles: visibleSubtitles, videoSize: finalImage.size) {
                        // 使用正常混合模式叠加字幕
                        let subtitleBlendFilter = MTIBlendFilter(blendMode: .normal)
                        subtitleBlendFilter.inputBackgroundImage = finalImage
                        subtitleBlendFilter.inputImage = subtitleImage
                        subtitleBlendFilter.intensity = 1.0

                        if let subtitleResult = subtitleBlendFilter.outputImage {
                          finalImage = subtitleResult

                          // 每120帧打印一次字幕状态（减少日志频率）
                          if frameCount % 120 == 0 {
                            print("📝 字幕显示中（缓存）:")
                            for subtitle in visibleSubtitles {
                              let remainingTime = subtitle.endTime - currentVideoTime
                              print("  - \(subtitle.text.prefix(15))... 剩余: \(String(format: "%.1f", remainingTime))s")
                            }
                          }
                        } else {
                          print("❌ 字幕合成失败")
                        }
                      } else {
                        if frameCount % 90 == 0 {
                          print("❌ 字幕缓存获取失败")
                        }
                      }
                    } else {
                      // 每300帧（10秒）打印一次无字幕状态（减少频率）
                      if frameCount % 300 == 0 {
                        print("📝 当前时间无字幕: \(String(format: "%.1f", currentVideoTime))s")
                      }
                    }
                } else {
                    // 每600帧（20秒）打印一次跳过字幕的状态
                    if frameCount % 600 == 0 {
                        print("📝 已跳过字幕处理（字幕数组为空或无效）")
                    }
                }

                // 添加去水印图片到第24帧（正中间位置）
                // 将水印显示扩展到更多帧，从第24帧开始，显示30帧（约1秒）
                if frameCount == 24, let watermarkImg = watermarkImage {
                    let videoSize = finalImage.size
                    let watermarkSize = watermarkImg.size

                    // 计算水印在视频中央的位置
                    let watermarkX = (videoSize.width - watermarkSize.width) / 2
                    let watermarkY = (videoSize.height - watermarkSize.height) / 2

                    // 使用MTIMultilayerCompositingFilter将水印叠加到正中间
                    let compositingFilter = MTIMultilayerCompositingFilter()
                    compositingFilter.inputBackgroundImage = finalImage

                    // 创建水印图层，位置在正中心
                    let watermarkLayer = MTILayer(
                        content: watermarkImg,
                        layoutUnit: .pixel,
                        position: CGPoint(x: watermarkX + watermarkSize.width/2, y: watermarkY + watermarkSize.height/2),
                        size: watermarkSize,
                        rotation: 0,
                        opacity: 0.2, // 修改透明度为1.0，使水印完全不透明
                        blendMode: .normal
                    )
                    compositingFilter.layers = [watermarkLayer]

                    if let watermarkedResult = compositingFilter.outputImage {
                        finalImage = watermarkedResult
                        if frameCount == 24 {
                            print("  - 视频尺寸: \(videoSize)")
                            print("  - 水印尺寸: \(watermarkSize)")
                            print("  - 水印位置: (\(watermarkX), \(watermarkY))")
                            print("  - 水印中心: (\(watermarkX + watermarkSize.width/2), \(watermarkY + watermarkSize.height/2))")
                        }
                    } else {
                        if frameCount == 24 {
                            print("❌ 水印合成失败")
                        }
                    }
                }

                // 创建输出PixelBuffer
                var outputPixelBuffer: CVPixelBuffer?
                let attrs = [
                  kCVPixelBufferCGImageCompatibilityKey: true,
                  kCVPixelBufferCGBitmapContextCompatibilityKey: true,
                  kCVPixelBufferMetalCompatibilityKey: true,
                  kCVPixelBufferWidthKey: Int(outputSize.width),
                  kCVPixelBufferHeightKey: Int(outputSize.height),
                  kCVPixelBufferPixelFormatTypeKey: kCVPixelFormatType_32BGRA
                ] as CFDictionary

                let status = CVPixelBufferCreate(
                  kCFAllocatorDefault,
                  Int(outputSize.width),
                  Int(outputSize.height),
                  kCVPixelFormatType_32BGRA,
                  attrs,
                  &outputPixelBuffer
                )

                guard status == kCVReturnSuccess, let pixelBuffer = outputPixelBuffer else {
                  print("❌ PixelBuffer创建失败: \(status)")
                  return
                }

                // 渲染到PixelBuffer
                try context.render(finalImage, to: pixelBuffer)

                // 写入视频 - 修复时间戳计算逻辑
                let presentationTime: CMTime
                if speedMultiplier == 1.0 {
                    // 🎯 关键修复：1倍速时使用原始帧计数，不调整时间戳
                    presentationTime = CMTime(value: Int64(outputFrameCount), timescale: 30)
                } else {
                    // 非1倍速时才进行时间戳调整
                    let originalPresentationTime = CMTime(value: Int64(outputFrameCount), timescale: 30)
                    presentationTime = CMTimeMultiplyByFloat64(originalPresentationTime, multiplier: 1.0 / speedMultiplier)
                }
                let success = adaptor.append(pixelBuffer, withPresentationTime: presentationTime)

                if success {
                  outputFrameCount += 1  // 成功写入后才增加输出帧计数

                  if frameCount % 90 == 0 {  // 每3秒打印一次处理信息
                    let currentTime = Double(outputFrameCount) / 30.0
                    let actualTime = CMTimeGetSeconds(presentationTime)
                    let dropRate = Float(totalDroppedFrames) / Float(frameCount) * 100
                    if speedMultiplier == 1.0 {
                      print("⭐ 1倍速进度: 第\(frameCount)帧->输出\(outputFrameCount)帧, 当前时间: \(String(format: "%.2f", currentTime))s, 实际时间: \(String(format: "%.2f", actualTime))s, 抽帧率: \(String(format: "%.1f", dropRate))%")
                    } else {
                      print("🚀 变速进度: 第\(frameCount)帧->输出\(outputFrameCount)帧, 原始时间: \(String(format: "%.2f", currentTime))s, 变速后时间: \(String(format: "%.2f", actualTime))s, 抽帧率: \(String(format: "%.1f", dropRate))%")
                    }
                  }
                } else {
                  print("❌ 写入第 \(frameCount) 帧失败")
                }

                frameCount += 1
                
                // 🎯 更新处理时间，防止超时
                lastProcessTime = Date()
                
                if frameCount % 30 == 0 || frameCount > 440 {
                  print("✅ 帧\(frameCount)处理完成，准备下一帧")
                }

              } catch {
                print("❌ 处理第 \(frameCount) 帧时出错: \(error)")
              }

              // 处理下一帧
              DispatchQueue.main.async {
                print("[调试] 递归调用processNextFrame，frameCount=\(frameCount)")
                processNextFrame()
              }
            }
          }
        }
      }
}