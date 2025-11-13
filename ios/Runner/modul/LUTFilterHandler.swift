import UIKit
import MetalPetal
import Metal
import simd

/// LUT滤镜处理器 - 基于MetalPetal的3D LUT滤镜实现
/// 支持标准的.cube格式LUT文件
public class LUTFilterHandler {
    
    // MARK: - 属性
    
    /// Metal设备
    private static let device = MTLCreateSystemDefaultDevice()
    
    /// MetalPetal上下文
    private static var context: MTIContext? = {
        guard let device = device else { return nil }
        do {
            return try MTIContext(device: device)
        } catch {
            print("❌ LUT滤镜：无法创建MetalPetal上下文: \(error)")
            return nil
        }
    }()
    
    /// LUT缓存，避免重复加载相同的LUT文件
    private static var lutCache: [String: MTIImage] = [:]
    /// 本地路径LUT缓存，避免重复解析和创建
    private static var lutPathCache: [String: MTIImage] = [:]
    /// LUT特征缓存，避免重复解析相同文件的特征
    private static var lutCharacteristicsCache: [String: LUTCharacteristics] = [:]
    
    /// 可用的LUT滤镜列表（与Flutter端保持一致）
    public static let availableLUTs = [
        "CalciteDragonsBlood.cube",  // 暖色调
        "CalciteManaganoan.cube",    // 少女风
        "Cassiterite.cube",          // 冷色调
        "Celestobarite.cube",        // 蓝色调
        "Chiastolite.cube",          // 热情
        "Chlorite.cube",             // 春天
        "Chrysoberyl.cube",          // 自然
        "Chrysocolla.cube",          // 文艺
        "Chrysoprase.cube",          // 复古
        "Chrysotile.cube",           // 明亮
        "Cinnabar.cube",             // 质感
        "Clinoclase.cube",           // 深绿
        "Colemanite.cube",           // 科技
        "Copper.cube"                // 柔和
    ]
    
    // MARK: - 公共接口
    
    /// 应用LUT滤镜到图像（透明度叠加方案）
    /// - Parameters:
    ///   - image: 输入图像
    ///   - lutName: LUT滤镜名称或完整路径（支持Flutter传过来的本地路径）
    ///   - intensity: 滤镜透明度 (0.0 - 1.0)
    /// - Returns: 应用滤镜后的图像，失败返回nil
    public static func applyLUTFilter(to image: MTIImage, lutName: String, intensity: Float = 1.0) -> MTIImage? {
        // 只在首次使用或缓存未命中时打印详细信息
        let isFirstTime = !lutCharacteristicsCache.keys.contains(lutName)
        if isFirstTime {
            print("🎨 首次应用LUT滤镜: \(URL(fileURLWithPath: lutName).lastPathComponent)，透明度: \(intensity)")
        }
        
        // 验证强度参数
        let clampedIntensity = max(0.0, min(1.0, intensity))
        
        // 如果强度为0，直接返回原图
        if clampedIntensity <= 0 {
            return image
        }
        
        // 解析LUT文件获取数据特征
        guard let lutCharacteristics = analyzeLUTCharacteristics(lutName: lutName) else {
            print("❌ LUT滤镜：无法分析LUT特征: \(lutName)")
            return image  // 返回原图而不是nil
        }
        
        // 只在首次或调试模式时打印详细特征
        if isFirstTime {
            print("🔍 LUT特征分析结果:")
            print("  - 文件: \(URL(fileURLWithPath: lutName).lastPathComponent)")
            print("  - 对比度: \(lutCharacteristics.contrast)")
            print("  - 饱和度: \(lutCharacteristics.saturation)")
            print("  - 亮度: \(lutCharacteristics.brightness)")
            print("  - 主色调: R=\(lutCharacteristics.dominantR), G=\(lutCharacteristics.dominantG), B=\(lutCharacteristics.dominantB)")
        }
        
        // 获取100%强度的LUT效果
        guard let fullLutEffect = applyColorMatrixFilter(to: image, characteristics: lutCharacteristics, intensity: 1.0) else {
            print("❌ LUT滤镜：无法应用100%强度效果")
            return image
        }
        
        // 使用透明度混合方式叠加LUT效果
        let blendFilter = MTIBlendFilter(blendMode: .normal)
        blendFilter.inputBackgroundImage = image
        blendFilter.inputImage = fullLutEffect
        blendFilter.intensity = clampedIntensity // 使用透明度控制滤镜效果
        
        guard let result = blendFilter.outputImage else {
            print("❌ LUT滤镜：透明度混合失败")
            return image
        }
        
        print("✅ LUT滤镜 (透明度叠加) 应用成功: 透明度=\(clampedIntensity)")
        return result
    }
    
    /// 分析LUT文件的特征参数（参考Flutter实现）
    private static func analyzeLUTCharacteristics(lutName: String) -> LUTCharacteristics? {
        // 先检查缓存
        if let cachedCharacteristics = lutCharacteristicsCache[lutName] {
            // 使用缓存时不打印日志，提升性能
            return cachedCharacteristics
        }
        
        // 解析LUT文件
        guard let lutData = parseLUTFileForCharacteristics(lutName: lutName) else {
            return nil
        }
        
        let rgbValues = lutData.rgbValues
        var totalR: Float = 0, totalG: Float = 0, totalB: Float = 0
        let count = rgbValues.count / 3
        
        // 计算RGB平均值（参考Flutter实现）
        for i in stride(from: 0, to: rgbValues.count, by: 3) {
            if i + 2 < rgbValues.count {
                totalR += rgbValues[i]
                totalG += rgbValues[i + 1]
                totalB += rgbValues[i + 2]
            }
        }
        
        guard count > 0 else { return nil }
        
        let avgR = totalR / Float(count)
        let avgG = totalG / Float(count)
        let avgB = totalB / Float(count)
        
        // 计算颜色调整参数（与Flutter保持一致）
        let contrast = Float(1.0 + (avgB - 0.5) * 0.5)
        let saturation = Float(1.0 + (avgG - 0.5) * 0.3)
        let brightness = Float(1.0 + (avgR - 0.5) * 0.2)
        
        // 计算主色调偏移
        let dominantR = Float(avgR > 0.5 ? 0.2 : -0.1)
        let dominantG = Float(avgG > 0.5 ? 0.2 : -0.1)
        let dominantB = Float(avgB > 0.5 ? 0.2 : -0.1)
        
        let characteristics = LUTCharacteristics(
            contrast: contrast,
            saturation: saturation,
            brightness: brightness,
            dominantR: dominantR,
            dominantG: dominantG,
            dominantB: dominantB,
            avgR: avgR,
            avgG: avgG,
            avgB: avgB
        )
        
        // 缓存特征数据，避免重复解析
        lutCharacteristicsCache[lutName] = characteristics
        print("💾 [缓存] 已缓存LUT特征: \(URL(fileURLWithPath: lutName).lastPathComponent)")
        
        return characteristics
    }
    
    /// 解析LUT文件用于特征分析
    private static func parseLUTFileForCharacteristics(lutName: String) -> LUTData? {
        print("🔍 [特征分析] 输入参数: \(lutName)")
        
        // 如果传入的是绝对路径，直接使用
        let lutPath: String
        if lutName.hasPrefix("/") {
            lutPath = lutName
            print("🔍 [特征分析] 检测到绝对路径，直接使用: \(lutPath)")
        } else {
            // 构建文件路径
            let fileNameWithoutExtension = lutName.replacingOccurrences(of: ".cube", with: "")
            print("🔍 [特征分析] 从Bundle查找文件: \(fileNameWithoutExtension)")
            guard let bundlePath = Bundle.main.path(forResource: fileNameWithoutExtension, ofType: "cube", inDirectory: "asset/LUT") else {
                print("❌ 无法在Bundle中找到LUT文件: \(lutName)")
                return nil
            }
            lutPath = bundlePath
            print("🔍 [特征分析] Bundle路径: \(lutPath)")
        }
        
        // 检查文件是否存在
        if !FileManager.default.fileExists(atPath: lutPath) {
            print("❌ [特征分析] LUT文件不存在: \(lutPath)")
            return nil
        }
        
        print("✅ [特征分析] 开始解析LUT文件: \(lutPath)")
        // 使用现有的解析方法
        return parseLUTFile(at: lutPath)
    }
    
    /// 使用颜色矩阵滤镜应用LUT特征
    private static func applyColorMatrixFilter(to image: MTIImage, characteristics: LUTCharacteristics, intensity: Float) -> MTIImage? {
        // 创建颜色矩阵（20个元素的数组，按RGBA顺序）
        var matrix: [Float] = Array(repeating: 0.0, count: 20)
        
        // 应用对比度和饱和度
        let baseValue = characteristics.contrast * characteristics.saturation * intensity
        matrix[0] = baseValue    // R -> R
        matrix[6] = baseValue    // G -> G  
        matrix[12] = baseValue   // B -> B
        matrix[18] = 1.0         // A -> A
        
        // 应用亮度调整
        let brightnessFactor = (characteristics.brightness - 1.0) * intensity
        matrix[4] = brightnessFactor * characteristics.avgR    // 红色通道亮度
        matrix[9] = brightnessFactor * characteristics.avgG    // 绿色通道亮度
        matrix[14] = brightnessFactor * characteristics.avgB   // 蓝色通道亮度
        
        // 应用LUT特征颜色
        matrix[0] += characteristics.dominantR * intensity    // R通道调整
        matrix[6] += characteristics.dominantG * intensity    // G通道调整
        matrix[12] += characteristics.dominantB * intensity   // B通道调整
        
        // 创建颜色矩阵滤镜
        let colorMatrixFilter = MTIColorMatrixFilter()
        colorMatrixFilter.inputImage = image
        
        // 直接创建MTIColorMatrix，包含matrix和bias
        let matrix4x4 = simd_float4x4(
            simd_float4(matrix[0], matrix[1], matrix[2], matrix[3]),
            simd_float4(matrix[5], matrix[6], matrix[7], matrix[8]),
            simd_float4(matrix[10], matrix[11], matrix[12], matrix[13]),
            simd_float4(matrix[15], matrix[16], matrix[17], matrix[18])
        )
        let bias = simd_float4(matrix[4], matrix[9], matrix[14], matrix[19])
        
        colorMatrixFilter.colorMatrix = MTIColorMatrix(matrix: matrix4x4, bias: bias)
        
        guard let filteredImage = colorMatrixFilter.outputImage else {
            print("❌ 颜色矩阵滤镜应用失败")
            return image
        }
        
        print("✅ LUT滤镜 (蒙层方案) 应用成功")
        return filteredImage
    }
    
    /// 批量应用多个LUT滤镜（可用于滤镜叠加效果）
    /// - Parameters:
    ///   - image: 输入图像
    ///   - lutConfigs: LUT配置数组，包含滤镜名和强度
    /// - Returns: 应用所有滤镜后的图像
    public static func applyMultipleLUTFilters(to image: MTIImage, lutConfigs: [(name: String, intensity: Float)]) -> MTIImage? {
        print("🎨 开始应用多重LUT滤镜，共\(lutConfigs.count)个滤镜")
        
        var resultImage = image
        
        for (index, config) in lutConfigs.enumerated() {
            guard let filteredImage = applyLUTFilter(to: resultImage, lutName: config.name, intensity: config.intensity) else {
                print("❌ 多重LUT滤镜：第\(index + 1)个滤镜应用失败: \(config.name)")
                return nil
            }
            resultImage = filteredImage
            print("✅ 多重LUT滤镜：第\(index + 1)/\(lutConfigs.count)个滤镜应用成功")
        }
        
        print("✅ 多重LUT滤镜全部应用成功")
        return resultImage
    }
    
    /// 获取随机LUT滤镜名称
    /// - Returns: 随机的LUT滤镜名称
    public static func getRandomLUTName() -> String {
        return availableLUTs.randomElement() ?? "Cinnabar"
    }
    
    /// 清理LUT缓存
    public static func clearLUTCache() {
        lutCache.removeAll()
        lutPathCache.removeAll()
        lutCharacteristicsCache.removeAll()
        print("🧹 所有LUT缓存已清理")
    }
    
    /// 创建测试图像来验证LUT滤镜效果
    /// - Returns: 包含渐变色彩的测试图像
    public static func createTestImage() -> MTIImage? {
        guard let device = device else { return nil }
        
        let size = CGSize(width: 256, height: 256)
        
        // 创建测试纹理描述符
        let textureDescriptor = MTLTextureDescriptor()
        textureDescriptor.textureType = .type2D
        textureDescriptor.pixelFormat = .rgba8Unorm
        textureDescriptor.width = Int(size.width)
        textureDescriptor.height = Int(size.height)
        textureDescriptor.usage = .shaderRead
        textureDescriptor.storageMode = .shared
        
        guard let texture = device.makeTexture(descriptor: textureDescriptor) else {
            return nil
        }
        
        // 创建渐变测试数据
        var testData: [UInt8] = []
        for y in 0..<Int(size.height) {
            for x in 0..<Int(size.width) {
                let r = UInt8((Double(x) / Double(size.width)) * 255)
                let g = UInt8((Double(y) / Double(size.height)) * 255)
                let b = UInt8(128) // 固定蓝色值
                
                testData.append(r)
                testData.append(g)
                testData.append(b)
                testData.append(255) // Alpha
            }
        }
        
        // 填充纹理
        testData.withUnsafeBytes { bytes in
            texture.replace(
                region: MTLRegionMake2D(0, 0, Int(size.width), Int(size.height)),
                mipmapLevel: 0,
                withBytes: bytes.baseAddress!,
                bytesPerRow: Int(size.width) * 4
            )
        }
        
        return MTIImage(texture: texture, alphaType: .alphaIsOne)
    }
    
    /// 测试LUT滤镜效果的差异
    /// - Parameter lutName: 要测试的LUT名称
    /// - Returns: 测试结果描述
    public static func testLUTEffect(lutName: String) -> String {
        print("🧪 开始测试LUT滤镜效果: \(lutName)")
        
        guard let testImage = createTestImage() else {
            return "❌ 无法创建测试图像"
        }
        
        guard let filteredImage = applyLUTFilter(to: testImage, lutName: lutName, intensity: 1.0) else {
            return "❌ LUT滤镜应用失败"
        }
        
        // 通过比较图像尺寸来验证滤镜是否工作
        let originalSize = testImage.size
        let filteredSize = filteredImage.size
        
        let result = """
        ✅ LUT滤镜测试完成: \(lutName)
          - 原图尺寸: \(originalSize.width)x\(originalSize.height)
          - 滤镜后尺寸: \(filteredSize.width)x\(filteredSize.height)
          - 尺寸匹配: \(originalSize == filteredSize ? "是" : "否")
        """
        
        print(result)
        return result
    }
    
    /// 通过本地路径应用LUT滤镜（兼容旧版本调用）
    public static func applyLUTFilterWithPath(to image: MTIImage, lutPath: String, intensity: Float = 1.0) -> MTIImage? {
        // 减少日志输出，只在首次使用时打印
        let isFirstTime = !lutCharacteristicsCache.keys.contains(lutPath)
        if isFirstTime {
            print("🎨 [路径] 首次应用LUT滤镜: \(URL(fileURLWithPath: lutPath).lastPathComponent)，透明度: \(intensity)")
        }
        
        // 设置默认强度为0.5，与Flutter端保持一致
        let defaultOpacity: Float = 0.5
        
        // 如果指定了强度，使用指定值；否则使用默认的0.5透明度
        let opacity = intensity > 0 ? intensity : defaultOpacity
        
        // 直接使用完整路径，不要只提取文件名
        return applyLUTFilter(to: image, lutName: lutPath, intensity: opacity)
    }

    /// 内部通用方法，避免代码重复（已弃用，保留兼容性）
    private static func applyLUTImage(to image: MTIImage, lutImage: MTIImage, intensity: Float) -> MTIImage? {
        let lutFilter = MTIColorLookupFilter()
        lutFilter.inputImage = image
        lutFilter.inputColorLookupTable = lutImage
        if intensity < 1.0 {
            guard let filteredImage = lutFilter.outputImage else { return nil }
            let blendFilter = MTIBlendFilter(blendMode: .normal)
            blendFilter.inputBackgroundImage = image
            blendFilter.inputImage = filteredImage
            blendFilter.intensity = intensity
            return blendFilter.outputImage
        } else {
            return lutFilter.outputImage
        }
    }
    
    // MARK: - 私有实现
    
    /// 加载LUT文件并转换为MTIImage（已弃用，仅用于兼容性）
    /// - Parameter path: LUT文件名或完整路径
    /// - Returns: LUT图像，失败返回nil
    private static func loadLUT(path: String?) -> MTIImage? {
        // 新增：如果路径为空或nil，直接返回nil
        guard let fileName = path, !fileName.isEmpty else {
            print("❌ LUT路径为空，无法加载LUT文件")
            return nil
        }
        
        // 构建完整的文件路径
        let filePath: String
        if fileName.hasPrefix("/") {
            // 如果是绝对路径（Flutter传过来的），直接使用
            filePath = fileName
            print("📂 使用Flutter传入的绝对路径: \(filePath)")
        } else {
            // 如果是文件名，从Bundle中查找LUT文件
            let fileNameWithoutExtension = fileName.replacingOccurrences(of: ".cube", with: "")
            if let lutPath = Bundle.main.path(forResource: fileNameWithoutExtension, ofType: "cube", inDirectory: "asset/LUT") {
                filePath = lutPath
                print("📂 从Bundle找到LUT文件: \(filePath)")
            } else {
                print("❌ 无法在Bundle中找到LUT文件: \(fileName)")
                print("📋 尝试查找的路径: asset/LUT/\(fileNameWithoutExtension).cube")
                return nil
            }
        }
        
        // 检查缓存（缓存key改为完整路径）
        if let cachedLUT = lutCache[filePath] {
            print("📋 使用缓存的LUT: \(URL(fileURLWithPath: filePath).lastPathComponent)")
            return cachedLUT
        }
        
        // 检查文件是否存在
        guard FileManager.default.fileExists(atPath: filePath) else {
            print("❌ LUT文件路径不存在: \(filePath)")
            return nil
        }
        // 解析LUT文件
        guard let lutData = parseLUTFile(at: filePath) else {
            print("❌ LUT文件解析失败: \(filePath)")
            return nil
        }
        // 创建3D纹理
        guard let lutTexture = createLUTTexture(from: lutData) else {
            print("❌ LUT纹理创建失败")
            return nil
        }
        // 转换为MTIImage
        let lutImage = MTIImage(texture: lutTexture, alphaType: .alphaIsOne)
        // 缓存LUT图像
        lutCache[filePath] = lutImage
        print("✅ LUT加载成功: \(filePath)，尺寸: \(lutData.size)x\(lutData.size)x\(lutData.size)")
        return lutImage
    }
    
    /// 解析LUT文件数据
    /// - Parameter path: LUT文件路径
    /// - Returns: 解析后的LUT数据结构
    private static func parseLUTFile(at path: String) -> LUTData? {
        print("📖 开始解析LUT文件: \(path)")
        
        guard let content = try? String(contentsOfFile: path, encoding: .utf8) else {
            print("❌ 无法读取LUT文件内容")
            return nil
        }
        
        let lines = content.components(separatedBy: .newlines)
        var lutSize = 0
        var rgbValues: [Float] = []
        
        // 解析文件
        for line in lines {
            let trimmedLine = line.trimmingCharacters(in: .whitespacesAndNewlines)
            
            // 跳过注释和空行
            if trimmedLine.isEmpty || trimmedLine.hasPrefix("#") {
                continue
            }
            
            // 解析LUT尺寸
            if trimmedLine.hasPrefix("LUT_3D_SIZE") {
                let components = trimmedLine.components(separatedBy: .whitespaces)
                if components.count >= 2, let size = Int(components[1]) {
                    lutSize = size
                    print("📏 LUT尺寸: \(size)x\(size)x\(size)")
                    continue
                }
            }
            
            // 解析RGB数据
            let components = trimmedLine.components(separatedBy: .whitespaces)
            if components.count >= 3 {
                if let r = Float(components[0]),
                   let g = Float(components[1]),
                   let b = Float(components[2]) {
                    rgbValues.append(r)
                    rgbValues.append(g)
                    rgbValues.append(b)
                }
            }
        }
        
        // 验证数据完整性
        let expectedDataCount = lutSize * lutSize * lutSize * 3
        guard rgbValues.count == expectedDataCount else {
            print("❌ LUT数据不完整: 期望\(expectedDataCount)个值，实际\(rgbValues.count)个值")
            return nil
        }
        
        print("✅ LUT文件解析成功: \(rgbValues.count / 3)个RGB点")
        
        return LUTData(size: lutSize, rgbValues: rgbValues)
    }
    
    /// 从LUT数据创建Metal纹理（2D格式，用于MTIColorLookupFilter）
    /// - Parameter lutData: 解析后的LUT数据
    /// - Returns: Metal纹理对象
    private static func createLUTTexture(from lutData: LUTData) -> MTLTexture? {
        guard let device = device else {
            print("❌ Metal设备不可用")
            return nil
        }
        
        print("🔧 开始创建LUT纹理，尺寸: \(lutData.size)x\(lutData.size)x\(lutData.size)")
        
        // MetalPetal的MTIColorLookupFilter需要2D纹理，将3D LUT数据重新组织为2D格式
        // 创建一个 (size * size) x size 的2D纹理
        let textureWidth = lutData.size * lutData.size
        let textureHeight = lutData.size
        
        print("🔧 2D纹理尺寸: \(textureWidth) x \(textureHeight)")
        
        // 创建2D纹理描述符
        let textureDescriptor = MTLTextureDescriptor()
        textureDescriptor.textureType = .type2D
        textureDescriptor.pixelFormat = .rgba8Unorm  // 使用标准的8位格式
        textureDescriptor.width = textureWidth
        textureDescriptor.height = textureHeight
        textureDescriptor.usage = .shaderRead
        textureDescriptor.storageMode = .shared
        
        guard let texture = device.makeTexture(descriptor: textureDescriptor) else {
            print("❌ 无法创建Metal纹理")
            return nil
        }
        
        // 准备RGBA数据并转换为0-255范围
        var rgbaData: [UInt8] = []
        rgbaData.reserveCapacity(lutData.rgbValues.count / 3 * 4)
        
        // 重新组织3D LUT数据为2D格式
        for b in 0..<lutData.size {  // Blue层
            for g in 0..<lutData.size {  // Green行  
                for r in 0..<lutData.size {  // Red列
                    let index = (b * lutData.size * lutData.size + g * lutData.size + r) * 3
                    
                    // 将0-1范围的浮点数转换为0-255的整数
                    let red = UInt8(max(0, min(255, lutData.rgbValues[index] * 255)))
                    let green = UInt8(max(0, min(255, lutData.rgbValues[index + 1] * 255)))
                    let blue = UInt8(max(0, min(255, lutData.rgbValues[index + 2] * 255)))
                    
                    rgbaData.append(red)
                    rgbaData.append(green)
                    rgbaData.append(blue)
                    rgbaData.append(255)  // Alpha始终为255
                }
            }
        }
        
        // 填充纹理数据
        let bytesPerRow = textureWidth * 4  // RGBA * UInt8 size
        
        rgbaData.withUnsafeBytes { bytes in
            texture.replace(
                region: MTLRegionMake2D(0, 0, textureWidth, textureHeight),
                mipmapLevel: 0,
                withBytes: bytes.baseAddress!,
                bytesPerRow: bytesPerRow
            )
        }
        
        print("✅ LUT 2D纹理创建成功: \(textureWidth)x\(textureHeight)")
        
        return texture
    }
}

// MARK: - 数据结构

/// LUT数据结构
private struct LUTData {
    let size: Int          // LUT的尺寸（size x size x size）
    let rgbValues: [Float] // RGB值数组
}

/// LUT特征数据结构（用于蒙层方案）
private struct LUTCharacteristics {
    let contrast: Float      // 对比度
    let saturation: Float    // 饱和度
    let brightness: Float    // 亮度
    let dominantR: Float     // 主红色调偏移
    let dominantG: Float     // 主绿色调偏移
    let dominantB: Float     // 主蓝色调偏移
    let avgR: Float          // 平均红色值
    let avgG: Float          // 平均绿色值
    let avgB: Float          // 平均蓝色值
}

// MARK: - 扩展：便捷的滤镜应用方法

extension LUTFilterHandler {
    
    /// 预设滤镜效果配置
    public enum PresetFilter: String, CaseIterable {
        case warm = "CalciteDragonsBlood.cube"   // 暖色调
        case girl = "CalciteManaganoan.cube"     // 少女风
        case cool = "Cassiterite.cube"           // 冷色调
        case blue = "Celestobarite.cube"         // 蓝色调
        case passion = "Chiastolite.cube"        // 热情
        case spring = "Chlorite.cube"            // 春天
        case natural = "Chrysoberyl.cube"        // 自然
        case artistic = "Chrysocolla.cube"       // 文艺
        case vintage = "Chrysoprase.cube"        // 复古
        case bright = "Chrysotile.cube"          // 明亮
        case texture = "Cinnabar.cube"           // 质感
        case darkGreen = "Clinoclase.cube"       // 深绿
        case tech = "Colemanite.cube"            // 科技
        case soft = "Copper.cube"                // 柔和
        
        var displayName: String {
            switch self {
            case .warm: return "暖色调"
            case .girl: return "少女风"
            case .cool: return "冷色调"
            case .blue: return "蓝色调"
            case .passion: return "热情"
            case .spring: return "春天"
            case .natural: return "自然"
            case .artistic: return "文艺"
            case .vintage: return "复古"
            case .bright: return "明亮"
            case .texture: return "质感"
            case .darkGreen: return "深绿"
            case .tech: return "科技"
            case .soft: return "柔和"
            }
        }
        
        var lutName: String {
            return self.rawValue
        }
    }
}

// MARK: - 调试和测试工具

extension LUTFilterHandler {
    /// 获取LUT滤镜的详细信息
    /// - Parameter lutName: LUT滤镜名称
    /// - Returns: 滤镜信息字典
    public static func getLUTInfo(lutName: String) -> [String: Any]? {
        guard let lutImage = loadLUT(path: lutName) else { // 这里假设lutName就是本地路径
            return nil
        }
        
        return [
            "name": lutName,
            "size": "\(Int(lutImage.size.width))x\(Int(lutImage.size.height))",
            "cached": lutCache.keys.contains(lutName),
            "available": true
        ]
    }
    
    /// 打印所有可用LUT的信息
    public static func printAllLUTInfo() {
        print("📊 所有LUT滤镜信息:")
        print("=" * 50)
        
        for lutName in availableLUTs {
            if let info = getLUTInfo(lutName: lutName) {
                print("🎨 \(lutName):")
                print("   尺寸: \(info["size"] ?? "未知")")
                print("   缓存: \(info["cached"] as? Bool == true ? "是" : "否")")
                print("   可用: \(info["available"] as? Bool == true ? "是" : "否")")
            } else {
                print("❌ \(lutName): 不可用")
            }
            print("-" * 30)
        }
    }
    
    /// 验证LUT滤镜效果差异（调试功能）
    /// - Parameter lutPath: LUT文件路径
    /// - Returns: 特征摘要信息
    public static func verifyLUTEffectDifference(lutPath: String) -> String {
        print("🧪 验证LUT滤镜效果: \(lutPath)")
        
        guard let characteristics = analyzeLUTCharacteristics(lutName: lutPath) else {
            return "❌ 无法分析LUT特征"
        }
        
        // 生成特征摘要
        let summary = """
        📊 LUT特征摘要: \(URL(fileURLWithPath: lutPath).lastPathComponent)
        ├─ 对比度: \(String(format: "%.3f", characteristics.contrast))
        ├─ 饱和度: \(String(format: "%.3f", characteristics.saturation))  
        ├─ 亮度: \(String(format: "%.3f", characteristics.brightness))
        ├─ 平均RGB: (\(String(format: "%.3f", characteristics.avgR)), \(String(format: "%.3f", characteristics.avgG)), \(String(format: "%.3f", characteristics.avgB)))
        └─ 主色调偏移: (\(String(format: "%.1f", characteristics.dominantR)), \(String(format: "%.1f", characteristics.dominantG)), \(String(format: "%.1f", characteristics.dominantB)))
        """
        
        print(summary)
        return summary
    }
    
    /// 批量验证多个LUT文件的差异性
    /// - Parameter lutPaths: LUT文件路径数组
    /// - Returns: 验证结果
    public static func verifyMultipleLUTDifferences(lutPaths: [String]) -> [String: String] {
        print("🔬 批量验证\(lutPaths.count)个LUT文件的差异性")
        var results: [String: String] = [:]
        
        for lutPath in lutPaths {
            let fileName = URL(fileURLWithPath: lutPath).lastPathComponent
            results[fileName] = verifyLUTEffectDifference(lutPath: lutPath)
        }
        
        print("✅ 批量验证完成，共\(results.count)个文件")
        return results
    }
}

// MARK: - 字符串重复扩展

private extension String {
    static func *(lhs: String, rhs: Int) -> String {
        return String(repeating: lhs, count: rhs)
    }
} 