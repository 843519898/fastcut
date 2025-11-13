//  pipVideoHandler.swift
//  专门处理前景视频（fgPath）相关的操作，供pipVideoMetalPetal调用
//  详细注释，便于理解和维护

import Foundation
import AVFoundation
import MetalPetal

/// 前景视频处理工具类
class PipVideoHandler {
    /// 前景视频相关上下文
    struct ForegroundContext {
        let asset: AVAsset
        let track: AVAssetTrack
        var reader: AVAssetReader
        var output: AVAssetReaderTrackOutput
        let duration: Double
        let size: CGSize
        var currentFrame: Int // 当前帧数
        var loopCount: Int    // 当前循环次数
    }

    /// 创建前景视频上下文（含循环播放reader）
    /// - Parameters:
    ///   - fgPath: 前景视频路径
    ///   - pixelFormatSettings: 像素格式设置
    /// - Returns: ForegroundContext
    /// - Throws: 相关错误
    static func createForegroundContext(fgPath: String, pixelFormatSettings: [String: Any]) throws -> ForegroundContext {
        let url = URL(fileURLWithPath: fgPath)
        let asset = AVAsset(url: url)
        guard let track = asset.tracks(withMediaType: .video).first else {
            throw NSError(domain: "PipVideoHandler", code: 1001, userInfo: [NSLocalizedDescriptionKey: "无法获取前景视频轨道"])
        }
        let duration = CMTimeGetSeconds(asset.duration)
        let size = track.naturalSize.applying(track.preferredTransform)
        let (reader, output) = try createReaderAndOutput(asset: asset, track: track, pixelFormatSettings: pixelFormatSettings)
        return ForegroundContext(asset: asset, track: track, reader: reader, output: output, duration: duration, size: size, currentFrame: 0, loopCount: 0)
    }

    /// 创建AVAssetReader和输出
    private static func createReaderAndOutput(asset: AVAsset, track: AVAssetTrack, pixelFormatSettings: [String: Any]) throws -> (AVAssetReader, AVAssetReaderTrackOutput) {
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: pixelFormatSettings)
        output.alwaysCopiesSampleData = false
        reader.add(output)
        return (reader, output)
    }

    /// 循环重建reader（用于前景视频循环播放）
    static func recreateReader(context: inout ForegroundContext, pixelFormatSettings: [String: Any]) throws {
        let (reader, output) = try createReaderAndOutput(asset: context.asset, track: context.track, pixelFormatSettings: pixelFormatSettings)
        context.reader = reader
        context.output = output
    }

    /// 获取下一个前景帧的MTIImage（自动处理循环、计数、异常）
    /// - Parameters:
    ///   - context: 前景上下文（会自动处理reader循环）
    ///   - needLoop: 是否需要循环
    ///   - totalFrames: 总帧数（用于判断是否循环）
    ///   - frameCount: 当前帧数
    ///   - pixelFormatSettings: 像素格式设置
    /// - Returns: (MTIImage?, 是否正常, 是否循环重启)
    static func nextForegroundImage(context: inout ForegroundContext, needLoop: Bool, totalFrames: Int, frameCount: Int, pixelFormatSettings: [String: Any]) -> (MTIImage?, Bool, Bool) {
        // 读取前景帧
        if let sample = context.output.copyNextSampleBuffer(),
           let pixelBuffer = CMSampleBufferGetImageBuffer(sample) {
            let image = MTIImage(cvPixelBuffer: pixelBuffer, alphaType: .alphaIsOne)
            context.currentFrame += 1
            if context.currentFrame % 30 == 0 || context.currentFrame > 440 {
                print("✅ 成功获取前景帧MTIImage，当前帧: \(context.currentFrame)，循环次数: \(context.loopCount)")
            }
            return (image, true, false)
        } else {
            // 需要循环播放
            if needLoop && frameCount < totalFrames {
                do {
                    try PipVideoHandler.recreateReader(context: &context, pixelFormatSettings: pixelFormatSettings)
                    if context.reader.startReading(),
                       let sample = context.output.copyNextSampleBuffer(),
                       let pixelBuffer = CMSampleBufferGetImageBuffer(sample) {
                        let image = MTIImage(cvPixelBuffer: pixelBuffer, alphaType: .alphaIsOne)
                        context.loopCount += 1
                        context.currentFrame = 1
                        print("🔄 前景视频循环播放启动成功，当前循环次数: \(context.loopCount)")
                        return (image, true, true)
                    } else {
                        print("❌ 重新启动前景reader失败或无法读取帧")
                        return (nil, false, true)
                    }
                } catch {
                    print("❌ 前景reader循环异常: \(error)")
                    return (nil, false, true)
                }
            } else {
                // 不需要循环，说明前景视频结束
                print("📱 前景视频读取完成，已达到处理限制或不需要循环")
                return (nil, false, false)
            }
        }
    }

    /// 前景帧缩放到目标尺寸
    static func scaleForegroundImage(_ image: MTIImage, to size: CGSize) -> MTIImage? {
        let scaleX = size.width / image.size.width
        let scaleY = size.height / image.size.height
        let scale = min(scaleX, scaleY)
        let filter = MTITransformFilter()
        filter.transform = CATransform3DMakeScale(scale, scale, 1.0)
        filter.inputImage = image
        return filter.outputImage
    }

    /// 前景帧与背景帧混合
    static func blendForeground(_ fg: MTIImage, background bg: MTIImage, intensity: Float = 0.1) -> MTIImage? {
        let blend = MTIBlendFilter(blendMode: .normal)
        blend.inputBackgroundImage = bg
        blend.inputImage = fg
        blend.intensity = intensity
        return blend.outputImage
    }
}
