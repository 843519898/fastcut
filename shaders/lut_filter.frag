#version 460 core

#include <flutter/runtime_effect.glsl>

// 输入
uniform vec2 uSize;
uniform float uTime;
uniform float uIntensity;
uniform sampler2D uTexture;
uniform sampler2D uLutTexture;
uniform float uLutSize;

// 输出
out vec4 fragColor;

// 输入纹理坐标
in vec2 localCoord;

vec3 applyLUT(vec3 color, sampler2D lutTexture, float lutSize) {
    // 确保颜色值在 [0,1] 范围内
    color = clamp(color, 0.0, 1.0);
    
    // 将颜色映射到 LUT 坐标
    float scale = (lutSize - 1.0) / lutSize;
    float offset = 1.0 / (2.0 * lutSize);
    
    vec3 lutCoord = color * scale + offset;
    
    // 计算 3D LUT 在 2D 纹理中的坐标
    // LUT 被展开为水平排列的切片
    float zSlice = lutCoord.z * (lutSize - 1.0);
    float zSlice0 = floor(zSlice);
    float zSlice1 = min(zSlice0 + 1.0, lutSize - 1.0);
    float zWeight = zSlice - zSlice0;
    
    // 计算两个 Z 切片的 UV 坐标
    vec2 uv0 = vec2(
        (zSlice0 * lutSize + lutCoord.x * lutSize) / (lutSize * lutSize),
        lutCoord.y
    );
    vec2 uv1 = vec2(
        (zSlice1 * lutSize + lutCoord.x * lutSize) / (lutSize * lutSize),
        lutCoord.y
    );
    
    // 采样两个切片并插值
    vec3 color0 = texture(lutTexture, uv0).rgb;
    vec3 color1 = texture(lutTexture, uv1).rgb;
    
    return mix(color0, color1, zWeight);
}

void main() {
    vec2 uv = localCoord / uSize;
    
    // 采样原始纹理
    vec3 originalColor = texture(uTexture, uv).rgb;
    
    // 应用 LUT (总是以完全强度应用)
    vec3 lutColor = applyLUT(originalColor, uLutTexture, uLutSize);
    
    // 创建完整LUT效果，然后使用强度值作为透明度
    // 这样，即使LUT较暗，降低强度也不会导致整体变暗
    vec4 originalColorVec4 = vec4(originalColor, 1.0);
    vec4 lutColorVec4 = vec4(lutColor, uIntensity);
    
    // 使用alpha混合方式叠加图层，保留原始亮度
    fragColor = mix(originalColorVec4, lutColorVec4, lutColorVec4.a);
}