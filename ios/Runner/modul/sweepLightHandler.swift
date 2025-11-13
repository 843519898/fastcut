import MetalPetal
import UIKit

/// 扫光效果处理器
public class SweepLightHandler {
    /// 混合扫光效果（只需图像入参和出参，内部处理所有扫光逻辑）
    /// - Parameters:
    ///   - borderedImage: 已经叠加好边框的图像
    ///   - frameCount: 当前帧数
    ///   - lastCycleIndex: 上一个扫光周期索引（会被更新）
    ///   - currentSweepDirection: 当前扫光方向（会被更新）
    ///   - sweepCycleDuration: 每个扫光周期的帧数（如150）
    ///   - sweepAnimationDuration: 每次扫光动画的帧数（如30）
    ///   - sweepDirectionNames: 扫光方向名称数组
    /// - Returns: 处理后的图像
    public static func mixSweepLight(
        borderedImage: MTIImage,
        frameCount: Int,
        lastCycleIndex: inout Int,
        currentSweepDirection: inout Int,
        sweepCycleDuration: Int,
        sweepAnimationDuration: Int,
        sweepDirectionNames: [String],
        needSweepLight: Bool
    ) -> MTIImage {
        if (!needSweepLight) {
           return borderedImage
        }
        // 添加扫光效果 - 每5秒重复一次
        let currentCycleIndex = frameCount / sweepCycleDuration
        let frameInCycle = frameCount % sweepCycleDuration

        // 检查是否进入新的扫光周期，如果是则随机选择新方向
        if currentCycleIndex != lastCycleIndex && frameInCycle == 0 {
            currentSweepDirection = Int.random(in: 0...3)
            lastCycleIndex = currentCycleIndex
            print("✨ 开始第\(currentCycleIndex + 1)个扫光周期，方向: \(sweepDirectionNames[currentSweepDirection])")
        }

        var finalImage = borderedImage

        // 只在每个周期的前 sweepAnimationDuration 帧进行扫光动画
        if frameInCycle < sweepAnimationDuration {
            let sweepProgress = Float(frameInCycle) / Float(sweepAnimationDuration)

            if let sweepLightImage = self.createSweepLightImage(
                progress: sweepProgress,
                size: borderedImage.size,
                sweepDirection: currentSweepDirection
            ) {
                // 将扫光效果合成到图像上，使用overlay混合模式保持色彩平衡
                let sweepBlendFilter = MTIBlendFilter(blendMode: .overlay)
                sweepBlendFilter.inputBackgroundImage = borderedImage
                sweepBlendFilter.inputImage = sweepLightImage
                sweepBlendFilter.intensity = 0.6  // 降低强度以保持LUT滤镜效果

                if let sweepResult = sweepBlendFilter.outputImage {
                    finalImage = sweepResult

                    // 每10帧打印一次扫光进度
                    if frameInCycle % 10 == 0 {
                        print("✨ 周期\(currentCycleIndex + 1) 扫光进度: \(Int(sweepProgress * 100))% (\(sweepDirectionNames[currentSweepDirection]))")
                    }
                } else {
                    print("⚠️ 扫光合成失败，使用原图像")
                }
            } else {
                print("⚠️ 创建扫光图像失败")
            }
        }

        return finalImage
    }


    /// 创建扫光效果图像
        /// - Parameters:
        ///   - progress: 扫光进度 (0.0 - 1.0)
        ///   - size: 画布尺寸
        ///   - sweepDirection: 扫光方向 (0: 左到右, 1: 右到左, 2: 上到下, 3: 下到上)
        /// - Returns: 扫光效果的MTIImage
        static func createSweepLightImage(progress: Float, size: CGSize, sweepDirection: Int = 0) -> MTIImage? {
            // 验证输入尺寸
            guard size.width > 0 && size.height > 0 else {
                print("❌ 扫光效果：无效的画布尺寸: \(size)")
                return nil
            }

            // 扫光配置
            let sweepWidth: CGFloat = 80.0  // 扫光带宽度
            let maxAlpha: CGFloat = 0.4    // 扫光最大透明度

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
                print("❌ 扫光效果：无法创建绘制上下文")
                return nil
            }

            // 清除背景为透明
            context.clear(CGRect(origin: .zero, size: size))

            // 计算扫光位置
            var sweepX: CGFloat = 0
            var sweepY: CGFloat = 0
            var sweepRect = CGRect.zero

            switch sweepDirection {
            case 0: // 左到右
                sweepX = (size.width + sweepWidth) * CGFloat(progress) - sweepWidth
                sweepRect = CGRect(x: sweepX, y: 0, width: sweepWidth, height: size.height)
            case 1: // 右到左
                sweepX = size.width - (size.width + sweepWidth) * CGFloat(progress)
                sweepRect = CGRect(x: sweepX, y: 0, width: sweepWidth, height: size.height)
            case 2: // 上到下
                sweepY = (size.height + sweepWidth) * CGFloat(progress) - sweepWidth
                sweepRect = CGRect(x: 0, y: sweepY, width: size.width, height: sweepWidth)
            case 3: // 下到上
                sweepY = size.height - (size.height + sweepWidth) * CGFloat(progress)
                sweepRect = CGRect(x: 0, y: sweepY, width: size.width, height: sweepWidth)
            default:
                sweepX = (size.width + sweepWidth) * CGFloat(progress) - sweepWidth
                sweepRect = CGRect(x: sweepX, y: 0, width: sweepWidth, height: size.height)
            }

            // 只有当扫光在画面内时才绘制
            let screenRect = CGRect(origin: .zero, size: size)
            if sweepRect.intersects(screenRect) {
                // 创建渐变颜色空间
                let locations: [CGFloat] = [0.0, 0.3, 0.7, 1.0]
                let colors: [CGFloat] = [
                    1.0, 1.0, 1.0, 0.0,        // 透明白色
                    1.0, 1.0, 1.0, maxAlpha,   // 半透明白色
                    1.0, 1.0, 1.0, maxAlpha,   // 半透明白色
                    1.0, 1.0, 1.0, 0.0         // 透明白色
                ]

                guard let gradient = CGGradient(colorSpace: colorSpace, colorComponents: colors, locations: locations, count: locations.count) else {
                    print("❌ 扫光效果：无法创建渐变")
                    return nil
                }

                // 设置渐变方向
                var startPoint = CGPoint.zero
                var endPoint = CGPoint.zero

                switch sweepDirection {
                case 0, 1: // 水平扫光
                    startPoint = CGPoint(x: sweepRect.minX, y: sweepRect.midY)
                    endPoint = CGPoint(x: sweepRect.maxX, y: sweepRect.midY)
                case 2, 3: // 垂直扫光
                    startPoint = CGPoint(x: sweepRect.midX, y: sweepRect.minY)
                    endPoint = CGPoint(x: sweepRect.midX, y: sweepRect.maxY)
                default:
                    startPoint = CGPoint(x: sweepRect.minX, y: sweepRect.midY)
                    endPoint = CGPoint(x: sweepRect.maxX, y: sweepRect.midY)
                }

                // 设置裁剪区域
                context.clip(to: sweepRect)

                // 绘制渐变
                context.drawLinearGradient(gradient, start: startPoint, end: endPoint, options: [])
            }

            // 创建CGImage
            guard let cgImage = context.makeImage() else {
                print("❌ 扫光效果：无法创建CGImage")
                return nil
            }

            // 转换为MTIImage
            let mtiImage = MTIImage(__cgImage: cgImage, options: [.SRGB: false], isOpaque: false)
            return mtiImage
        }
}
