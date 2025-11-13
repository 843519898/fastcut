//
//  LUTShader.metal
//  Runner
//
//  Metal shader for LUT (Look-Up Table) filtering
//  支持3D LUT颜色查找表滤镜的Metal着色器
//

#include <metal_stdlib>
using namespace metal;

// 顶点着色器输入结构
struct VertexIn {
    float4 position [[attribute(0)]];
    float2 texCoord [[attribute(1)]];
};

// 顶点着色器输出结构
struct VertexOut {
    float4 position [[position]];
    float2 texCoord;
};

// 顶点着色器
vertex VertexOut lutVertexShader(VertexIn in [[stage_in]]) {
    VertexOut out;
    out.position = in.position;
    out.texCoord = in.texCoord;
    return out;
}

// 3D LUT应用函数
float3 applyLUT3D(float3 color, texture3d<float> lutTexture, sampler lutSampler, float lutSize) {
    // 确保颜色值在 [0,1] 范围内
    color = clamp(color, 0.0, 1.0);
    
    // 将颜色映射到 LUT 3D 纹理坐标
    // LUT 大小通常是 64x64x64，但可以是其他尺寸
    float scale = (lutSize - 1.0) / lutSize;
    float offset = 1.0 / (2.0 * lutSize);
    
    float3 lutCoord = color * scale + offset;
    
    // 从3D LUT纹理中采样
    return lutTexture.sample(lutSampler, lutCoord).rgb;
}

// 2D LUT应用函数（兼容展开的LUT格式）
float3 applyLUT2D(float3 color, texture2d<float> lutTexture, sampler lutSampler, float lutSize) {
    // 确保颜色值在 [0,1] 范围内
    color = clamp(color, 0.0, 1.0);
    
    // 将颜色映射到 LUT 坐标
    float scale = (lutSize - 1.0) / lutSize;
    float offset = 1.0 / (2.0 * lutSize);
    
    float3 lutCoord = color * scale + offset;
    
    // 计算 3D LUT 在 2D 纹理中的坐标
    // LUT 被展开为水平排列的切片
    float zSlice = lutCoord.z * (lutSize - 1.0);
    float zSlice0 = floor(zSlice);
    float zSlice1 = min(zSlice0 + 1.0, lutSize - 1.0);
    float zWeight = zSlice - zSlice0;
    
    // 计算两个 Z 切片的 UV 坐标
    float2 uv0 = float2(
        (zSlice0 * lutSize + lutCoord.x * lutSize) / (lutSize * lutSize),
        lutCoord.y
    );
    float2 uv1 = float2(
        (zSlice1 * lutSize + lutCoord.x * lutSize) / (lutSize * lutSize),
        lutCoord.y
    );
    
    // 采样两个切片并插值
    float3 color0 = lutTexture.sample(lutSampler, uv0).rgb;
    float3 color1 = lutTexture.sample(lutSampler, uv1).rgb;
    
    return mix(color0, color1, zWeight);
}

// 片段着色器 - 3D LUT版本
fragment float4 lutFragmentShader3D(VertexOut in [[stage_in]],
                                   texture2d<float> inputTexture [[texture(0)]],
                                   texture3d<float> lutTexture [[texture(1)]],
                                   sampler inputSampler [[sampler(0)]],
                                   sampler lutSampler [[sampler(1)]],
                                   constant float &intensity [[buffer(0)]],
                                   constant float &lutSize [[buffer(1)]]) {
    
    // 采样原始纹理
    float4 originalColor = inputTexture.sample(inputSampler, in.texCoord);
    
    // 应用 3D LUT
    float3 lutColor = applyLUT3D(originalColor.rgb, lutTexture, lutSampler, lutSize);
    
    // 创建完整LUT效果，然后使用强度值作为透明度
    // 这样，即使LUT较暗，降低强度也不会导致整体变暗
    float4 originalColorVec4 = float4(originalColor.rgb, 1.0);
    float4 lutColorVec4 = float4(lutColor, intensity);
    
    // 使用alpha混合方式叠加图层，保留原始亮度
    return mix(originalColorVec4, lutColorVec4, lutColorVec4.a);
}

// 片段着色器 - 2D LUT版本（展开格式）
fragment float4 lutFragmentShader2D(VertexOut in [[stage_in]],
                                   texture2d<float> inputTexture [[texture(0)]],
                                   texture2d<float> lutTexture [[texture(1)]],
                                   sampler inputSampler [[sampler(0)]],
                                   sampler lutSampler [[sampler(1)]],
                                   constant float &intensity [[buffer(0)]],
                                   constant float &lutSize [[buffer(1)]]) {
    
    // 采样原始纹理
    float4 originalColor = inputTexture.sample(inputSampler, in.texCoord);
    
    // 应用 2D LUT
    float3 lutColor = applyLUT2D(originalColor.rgb, lutTexture, lutSampler, lutSize);
    
    // 创建完整LUT效果，然后使用强度值作为透明度
    // 这样，即使LUT较暗，降低强度也不会导致整体变暗
    float4 originalColorVec4 = float4(originalColor.rgb, 1.0);
    float4 lutColorVec4 = float4(lutColor, intensity);
    
    // 使用alpha混合方式叠加图层，保留原始亮度
    return mix(originalColorVec4, lutColorVec4, lutColorVec4.a);
}

// 简单的不透明度调整着色器
fragment float4 opacityFragmentShader(VertexOut in [[stage_in]],
                                     texture2d<float> inputTexture [[texture(0)]],
                                     sampler inputSampler [[sampler(0)]],
                                     constant float &opacity [[buffer(0)]]) {
    
    float4 color = inputTexture.sample(inputSampler, in.texCoord);
    color.a *= opacity;
    return color;
}

// 混合两个纹理的着色器
fragment float4 blendFragmentShader(VertexOut in [[stage_in]],
                                   texture2d<float> baseTexture [[texture(0)]],
                                   texture2d<float> overlayTexture [[texture(1)]],
                                   sampler baseSampler [[sampler(0)]],
                                   sampler overlaySampler [[sampler(1)]],
                                   constant float &blendFactor [[buffer(0)]]) {
    
    float4 baseColor = baseTexture.sample(baseSampler, in.texCoord);
    float4 overlayColor = overlayTexture.sample(overlaySampler, in.texCoord);
    
    // 普通混合模式
    float4 blendedColor = mix(baseColor, overlayColor, overlayColor.a * blendFactor);
    
    return blendedColor;
}