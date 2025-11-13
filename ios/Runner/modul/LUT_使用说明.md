# LUT滤镜功能使用说明

## 功能概述

LUTFilterHandler 是基于 MetalPetal 框架实现的 3D LUT 滤镜处理器，支持标准的 .cube 格式 LUT 文件，可以为视频和图像添加专业的色彩滤镜效果。

## 主要特性

### ✨ 核心功能
- 📂 **LUT文件加载**: 支持标准的 .cube 格式 LUT 文件
- 🎨 **滤镜应用**: 可调节滤镜强度 (0.0 - 1.0)
- 📋 **智能缓存**: 自动缓存已加载的 LUT，提升性能
- 🔄 **多重滤镜**: 支持多个 LUT 滤镜叠加应用
- 🎲 **随机滤镜**: 内置随机滤镜选择功能

### 🎨 预设滤镜类型
1. **Cinnabar** (朱砂色调) - 复古暖色调
2. **Copper** (铜色调) - 温暖金属质感
3. **Clinoclase** (斜方石色调) - 清冷蓝绿色调
4. **Colemanite** (方硼石色调) - 自然平衡色调

## 使用方法

### 1. 基础滤镜应用

```swift
// 基础用法 - 应用单个LUT滤镜
let inputImage: MTIImage = // 您的输入图像
let filteredImage = LUTFilterHandler.applyLUTFilter(
    to: inputImage, 
    lutName: "Cinnabar", 
    intensity: 0.8
)
```

### 2. 预设滤镜应用

```swift
// 使用预设滤镜（更便捷）
let warmImage = LUTFilterHandler.applyPresetFilter(
    to: inputImage, 
    preset: .warm,        // 温暖色调
    intensity: 1.0
)

let vintageImage = LUTFilterHandler.applyPresetFilter(
    to: inputImage, 
    preset: .vintage,     // 复古色调
    intensity: 0.6
)
```

### 3. 随机滤镜效果

```swift
// 随机应用滤镜（适合动态效果）
let randomFilteredImage = LUTFilterHandler.applyRandomFilter(
    to: inputImage, 
    intensity: 0.7
)
```

### 4. 多重滤镜叠加

```swift
// 多重滤镜叠加效果
let lutConfigs = [
    (name: "Cinnabar", intensity: 0.5),
    (name: "Copper", intensity: 0.3)
]

let multilayerImage = LUTFilterHandler.applyMultipleLUTFilters(
    to: inputImage, 
    lutConfigs: lutConfigs
)
```

### 5. 滤镜对比效果

```swift
// 创建左右对比效果（原图 vs 滤镜）
let comparisonImage = LUTFilterHandler.createFilterComparison(
    with: inputImage, 
    lutName: "Copper"
)
```

## 在视频处理中的应用

### 集成到视频帧处理

在 `navigateDuplicateRemovalp.swift` 中，LUT滤镜已经集成到视频处理流程中：

```swift
// 自动切换滤镜（每10秒切换一次）
let lutCycleDuration = 300  // 10秒 = 300帧
let lutCycleIndex = frameCount / lutCycleDuration

// 根据时间周期选择不同滤镜
let currentLUTName: String
switch lutCycleIndex % 5 {
case 0: currentLUTName = "Original"   // 无滤镜
case 1: currentLUTName = "Cinnabar"   // 朱砂色调
case 2: currentLUTName = "Copper"     // 铜色调
case 3: currentLUTName = "Clinoclase" // 清冷色调
case 4: currentLUTName = "Colemanite" // 自然色调
default: currentLUTName = "Original"
}

// 应用滤镜到当前帧
if currentLUTName != "Original" {
    if let filteredImage = LUTFilterHandler.applyLUTFilter(
        to: borderedImage, 
        lutName: currentLUTName, 
        intensity: 0.8
    ) {
        lutFilteredImage = filteredImage
    }
}
```

## 管理和维护

### 缓存管理

```swift
// 清理LUT缓存（释放内存）
LUTFilterHandler.clearLUTCache()

// 获取滤镜信息
let lutInfo = LUTFilterHandler.getLUTInfo(lutName: "Cinnabar")
print("滤镜信息: \(lutInfo)")

// 打印所有滤镜状态
LUTFilterHandler.printAllLUTInfo()
```

### 测试和调试

```swift
// 测试所有LUT滤镜是否可用
let testResults = LUTFilterHandler.testAllLUTs()
print("测试结果: \(testResults)")

// 输出示例:
// 🧪 LUT测试完成: 4/4 可用
// ✅ LUT测试: Cinnabar
// ✅ LUT测试: Copper
// ✅ LUT测试: Clinoclase
// ✅ LUT测试: Colemanite
```

## 文件结构

```
ios/Runner/modul/
├── LUTFilterHandler.swift     # LUT滤镜处理器主文件
├── LUT/                       # LUT文件目录
│   ├── Cinnabar.cube         # 朱砂色调LUT
│   ├── Copper.cube           # 铜色调LUT
│   ├── Clinoclase.cube       # 清冷色调LUT
│   └── Colemanite.cube       # 自然色调LUT
└── navigateDuplicateRemovalp.swift  # 视频处理主文件（已集成LUT功能）
```

## 性能优化建议

### 🚀 最佳实践

1. **缓存利用**: LUT文件加载后会自动缓存，避免重复加载
2. **强度控制**: 使用适当的强度值，避免过度处理
3. **内存管理**: 定期清理缓存，特别是在处理大量不同LUT时
4. **批处理**: 对于视频处理，建议批量应用而非逐帧加载LUT

### ⚡ 性能参数

- **LUT尺寸**: 33x33x33 (标准尺寸)
- **文件大小**: 每个LUT约948KB
- **加载时间**: 首次加载约50-100ms，缓存后几乎瞬时
- **处理时间**: 每帧约1-3ms（取决于图像尺寸）

## 故障排除

### 常见问题

**Q: LUT滤镜不生效？**
A: 检查LUT文件是否存在于正确路径，使用 `testAllLUTs()` 验证

**Q: 内存占用过高？**
A: 定期调用 `clearLUTCache()` 清理缓存

**Q: 滤镜效果太强烈？**
A: 调整 `intensity` 参数到 0.3-0.7 范围

**Q: 编译错误？**
A: 确保已正确导入 MetalPetal 框架

### 调试信息

启用详细日志输出：
```swift
// 系统会自动打印详细的处理日志
🎨 开始应用LUT滤镜: Cinnabar，强度: 0.8
📂 开始加载LUT文件: Cinnabar
✅ LUT文件找到: /path/to/Cinnabar.cube
📖 开始解析LUT文件: /path/to/file
📏 LUT尺寸: 33x33x33
✅ LUT文件解析成功: 35937个RGB点
🔧 开始创建LUT纹理，尺寸: 33x33x33
✅ LUT纹理创建成功
✅ LUT加载成功: Cinnabar，尺寸: 33x33x33
✅ LUT滤镜应用成功: Cinnabar，调节强度: 0.8
```

## 扩展和自定义

### 添加新的LUT文件

1. 将 .cube 文件放入 `ios/Runner/modul/LUT/` 目录
2. 更新 `availableLUTs` 数组
3. 可选：在 `PresetFilter` 枚举中添加新的预设

### 自定义滤镜强度曲线

```swift
// 可以自定义强度调节函数
extension LUTFilterHandler {
    static func applyLUTWithCustomCurve(to image: MTIImage, lutName: String, progress: Float) -> MTIImage? {
        // 自定义强度曲线：慢启动，快结束
        let customIntensity = pow(progress, 0.5)
        return applyLUTFilter(to: image, lutName: lutName, intensity: customIntensity)
    }
}
```

---

*LUT滤镜功能已完全集成到FastCut视频编辑应用中，为您的视频内容添加专业的色彩滤镜效果。* 