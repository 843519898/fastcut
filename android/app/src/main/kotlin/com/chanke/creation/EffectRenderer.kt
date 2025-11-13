package com.chanke.creation

// Imports for GIF decoding
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.drawable.Drawable
import android.opengl.GLES11Ext
import android.opengl.GLES30
import android.opengl.GLUtils
import android.util.Log
import com.bumptech.glide.Glide
import com.bumptech.glide.load.resource.gif.GifDrawable
import com.bumptech.glide.request.target.CustomTarget
import com.bumptech.glide.request.transition.Transition
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext
import java.io.BufferedReader
import java.io.File
import java.io.FileInputStream
import java.io.InputStreamReader
import java.lang.reflect.Field
import kotlin.coroutines.resume
import android.graphics.Matrix as GraphicsMatrix
import java.nio.ByteBuffer
import java.nio.ByteOrder
import androidx.core.graphics.createBitmap
import androidx.core.graphics.toColorInt
import com.chanke.creation.bean.LUT3DData
import com.chanke.creation.bean.SubtitleData
import com.chanke.creation.bean.SubtitleItem


/**
 * 特效渲染器，支持画中画、贴纸、边框和扫光效果
 */
class EffectRenderer(private val context: Context) : GLVideoRenderer() {
    
    companion object {
        private const val TAG = "EffectRenderer"
        
        fun getAvailableLUTFiles(context: Context): List<String> {
            return try {
                context.assets.list("luts")?.filter { it.endsWith(".cube") } ?: emptyList()
            } catch (e: Exception) {
                Log.e(TAG, "获取LUT文件列表失败", e)
                emptyList()
            }
        }

        /**
         * 从文件路径解析Cube格式的3D LUT
         */
        internal fun parseCubeFileeTo3DLUT(filePath: String): LUT3DData? {
            return try {
                FileInputStream(filePath).use { inputStream ->
                    val reader = BufferedReader(InputStreamReader(inputStream))

                    var lutSize = 33 // 默认LUT大小
                    val lutData = mutableListOf<FloatArray>()

                    reader.forEachLine { line ->
                        val trimmedLine = line.trim()
                        when {
                            trimmedLine.startsWith("LUT_3D_SIZE") -> {
                                lutSize = trimmedLine.split("\\s+".toRegex())[1].toInt()
                            }
                            trimmedLine.startsWith("#") || trimmedLine.isEmpty() ||
                                    trimmedLine.startsWith("TITLE") ||
                                    trimmedLine.startsWith("LUT_3D_INPUT_RANGE") ||
                                    trimmedLine.startsWith("DOMAIN_MIN") ||
                                    trimmedLine.startsWith("DOMAIN_MAX") -> {
                                // Skip
                            }
                            else -> {
                                val values = trimmedLine.split("\\s+".toRegex())
                                if (values.size >= 3) {
                                    try {
                                        val r = values[0].toFloat().coerceIn(0f, 1f)
                                        val g = values[1].toFloat().coerceIn(0f, 1f)
                                        val b = values[2].toFloat().coerceIn(0f, 1f)
                                        lutData.add(floatArrayOf(r, g, b))
                                    } catch (e: NumberFormatException) {
                                        // Skip invalid line
                                    }
                                }
                            }
                        }
                    }

                    val expectedSize = lutSize * lutSize * lutSize
                    if (lutData.size != expectedSize) {
                        Log.w(TAG, "LUT数据大小不匹配: 期望 $expectedSize，实际 ${lutData.size}")
                    }

                    convertTo3DTextureData(lutData, lutSize)
                }
            } catch (e: Exception) {
                Log.e(TAG, "解析cube文件失败: $filePath", e)
                null
            }
        }



        private fun convertTo3DTextureData(lutData: List<FloatArray>, lutSize: Int): LUT3DData {
            val textureData = FloatArray(lutSize * lutSize * lutSize * 3)
            var dataIndex = 0
            for (z in 0 until lutSize) {
                for (y in 0 until lutSize) {
                    for (x in 0 until lutSize) {
                        val lutIndex = z * lutSize * lutSize + y * lutSize + x
                        if (lutIndex < lutData.size) {
                            val rgbData = lutData[lutIndex]
                            textureData[dataIndex * 3] = rgbData[0]
                            textureData[dataIndex * 3 + 1] = rgbData[1]
                            textureData[dataIndex * 3 + 2] = rgbData[2]
                        }
                        dataIndex++
                    }
                }
            }
            return LUT3DData(textureData, lutSize)
        }

        fun getLUTDisplayName(fileName: String): String {
            return fileName.substringBeforeLast(".")
        }
        
        // 扫光方向预设
        object SweepDirection {
            val LEFT_TO_RIGHT = floatArrayOf(1.0f, 0.0f)       // 水平从左到右
            val RIGHT_TO_LEFT = floatArrayOf(-1.0f, 0.0f)      // 水平从右到左  
            val TOP_TO_BOTTOM = floatArrayOf(0.0f, 1.0f)       // 垂直从上到下
            val BOTTOM_TO_TOP = floatArrayOf(0.0f, -1.0f)      // 垂直从下到上
            val DIAGONAL_LT_RB = floatArrayOf(1.0f, 1.0f)      // 对角线：左上到右下
            val DIAGONAL_RT_LB = floatArrayOf(-1.0f, 1.0f)     // 对角线：右上到左下
            val DIAGONAL_LB_RT = floatArrayOf(1.0f, -1.0f)     // 对角线：左下到右上
            val DIAGONAL_RB_LT = floatArrayOf(-1.0f, -1.0f)    // 对角线：右下到左上
        }
        
        // 画中画顶点着色器
        private const val PIP_VERTEX_SHADER = """#version 300 es
            in vec4 aPosition;
            in vec2 aTextureCoord;
            out vec2 vTextureCoord;
            uniform mat4 uMVPMatrix;
            uniform mat4 uSTMatrix;
            
            void main() {
                gl_Position = uMVPMatrix * aPosition;
                vTextureCoord = (uSTMatrix * vec4(aTextureCoord, 0.0, 1.0)).xy;
            }
        """
        
        // 画中画片段着色器
        private const val PIP_FRAGMENT_SHADER = """#version 300 es
            #extension GL_OES_EGL_image_external_essl3 : require
            precision mediump float;
            in vec2 vTextureCoord;
            out vec4 fragColor;
            uniform samplerExternalOES sBackgroundTexture;
            uniform samplerExternalOES sForegroundTexture;
            uniform float uPipAlpha;
            uniform vec4 uPipRect; // x, y, width, height
            
            void main() {
                vec4 bgColor = texture(sBackgroundTexture, vTextureCoord);
                
                // 检查是否在画中画区域内
                vec2 pipCoord = (vTextureCoord - uPipRect.xy) / uPipRect.zw;
                if (pipCoord.x >= 0.0 && pipCoord.x <= 1.0 && 
                    pipCoord.y >= 0.0 && pipCoord.y <= 1.0) {
                    vec4 fgColor = texture(sForegroundTexture, pipCoord);
                    fragColor = mix(bgColor, fgColor, fgColor.a * uPipAlpha);
                } else {
                    fragColor = bgColor;
                }
            }
        """
        
        // 特效混合片段着色器
        private const val EFFECT_FRAGMENT_SHADER = """#version 300 es
            precision mediump float;
            precision mediump sampler2D;
            precision mediump sampler3D;  // 明确声明3D采样器精度，兼容华为等设备
            
            in vec2 vTextureCoord;
            out vec4 fragColor;
            
            // --- 输入纹理 ---
            uniform sampler2D sTexture;
            
            // --- 特效纹理 ---
            uniform sampler2D sStickerTexture;
            uniform sampler2D sBorderTexture;
            uniform sampler2D sWatermarkTexture;
            uniform mediump sampler3D sLutTexture;
            
            // --- 全局参数 ---
            uniform float uTime;
            uniform vec2 uResolution;

            // --- 贴纸参数 ---
            uniform float uStickerAlpha;
            uniform vec2 uStickerSize;
            
            // --- 边框参数 ---
            uniform float uBorderAlpha;
            
            // --- 水印参数 ---
            uniform float uWatermarkAlpha;
            uniform int uCurrentFrameIndex;  // 当前帧索引
            uniform int uWatermarkFrameIndex; // 水印应显示的帧索引
            
            // --- 扫光参数 ---
            uniform float uSweepLightIntensity;
            uniform float uSweepLightWidth;
            uniform float uSweepLightAlpha;
            uniform vec2 uSweepLightDirection;
            
            // --- LUT滤镜参数 ---
            uniform bool uLutEnabled;
            uniform float uLutIntensity;

            // --- 字幕参数 ---
            uniform sampler2D sSubtitleTexture;
            uniform float uSubtitleAlpha;
            uniform vec4 uSubtitleRect; // x, y, width, height

            // 扫光效果
            vec3 sweepLight(vec2 uv, float time, float width, float alpha, vec2 direction) {
                vec2 normalizedDirection = normalize(direction);
                float projection = dot(uv, normalizedDirection);
                float sweepPos = fract(time * 0.3) * 2.0 - 0.5;
                float distance = abs(projection - sweepPos);
                float sweep = smoothstep(width, 0.0, distance);
                return vec3(sweep) * uSweepLightIntensity * alpha;
            }
            
            void main() {
                vec4 baseColor = texture(sTexture, vTextureCoord);
                
                // --- 1. 应用LUT滤镜 ---
                if (uLutEnabled && uLutIntensity > 0.0) {
                    // 安全的LUT采样 - 添加边界检查和fallback
                    vec3 clampedColor = clamp(baseColor.rgb, 0.0, 1.0);
                    vec3 lutColor = texture(sLutTexture, clampedColor).rgb;
                    
                    // 检查LUT采样是否成功（避免黑屏）
                    float lutColorSum = dot(lutColor, vec3(1.0));
                    if (lutColorSum > 0.0) {
                        baseColor.rgb = mix(baseColor.rgb, lutColor, uLutIntensity);
                    }
                    // 如果LUT采样失败，保持原始颜色不变
                }
                
                // --- 2. 添加贴纸 ---
                if (uStickerAlpha > 0.0) {
                    vec2 stickerPixelSize = uStickerSize;
                    vec2 normalizedStickerSize = stickerPixelSize / uResolution;
                    float margin = 0.05;
                    vec2 stickerPos = vec2(1.0 - normalizedStickerSize.x - margin, margin);
                    vec2 stickerArea = step(stickerPos, vTextureCoord) * step(vTextureCoord, stickerPos + normalizedStickerSize);
                    float inStickerArea = stickerArea.x * stickerArea.y;
                    
                    if (inStickerArea > 0.0) {
                        vec2 stickerTexCoord = (vTextureCoord - stickerPos) / normalizedStickerSize;
                        vec4 stickerColor = texture(sStickerTexture, stickerTexCoord);
                        if (stickerColor.a > 0.0) {
                            baseColor = mix(baseColor, stickerColor, stickerColor.a * uStickerAlpha);
                        }
                    }
                }
                
                // --- 3. 添加边框 ---
                vec4 borderColor = texture(sBorderTexture, vTextureCoord);
                if (borderColor.a > 0.0) {
                    baseColor = mix(baseColor, borderColor, borderColor.a * uBorderAlpha);
                }
                
                // --- 4. 添加水印（居中显示，只在第24帧）---
                if (uWatermarkAlpha > 0.0 && uCurrentFrameIndex == uWatermarkFrameIndex) {
                    // 将水印放在视频正中间
                    vec2 watermarkCenter = vec2(0.5, 0.5); // 视频中心
                    vec2 watermarkSize = vec2(0.1, 0.1 * (22.0/75.0));   // 水印大小为视频的30%宽，并保持75/22的宽高比
                    vec2 watermarkStart = watermarkCenter - watermarkSize/2.0; // 左上角
                    vec2 watermarkEnd = watermarkStart + watermarkSize;        // 右下角
                    
                    // 检查当前像素是否在水印区域内
                    if (vTextureCoord.x >= watermarkStart.x && vTextureCoord.x <= watermarkEnd.x && 
                        vTextureCoord.y >= watermarkStart.y && vTextureCoord.y <= watermarkEnd.y) {
                        // 将坐标映射到水印纹理坐标空间
                        vec2 watermarkCoord = (vTextureCoord - watermarkStart) / watermarkSize;
                        vec4 watermarkColor = texture(sWatermarkTexture, watermarkCoord);
                        if (watermarkColor.a > 0.0) {
                            baseColor = mix(baseColor, watermarkColor, watermarkColor.a * uWatermarkAlpha);
                        }
                    }
                }
                
                // --- 5. 添加字幕 ---
                if (uSubtitleAlpha > 0.0) {
                    // 检查是否在字幕区域内
                    vec2 subtitleCoord = (vTextureCoord - uSubtitleRect.xy) / uSubtitleRect.zw;
                    if (subtitleCoord.x >= 0.0 && subtitleCoord.x <= 1.0 && 
                        subtitleCoord.y >= 0.0 && subtitleCoord.y <= 1.0) {
                        // 翻转Y轴坐标以修正镜像显示问题
                        subtitleCoord.y = 1.0 - subtitleCoord.y;
                        vec4 subtitleColor = texture(sSubtitleTexture, subtitleCoord);
                        if (subtitleColor.a > 0.0) {
                            baseColor = mix(baseColor, subtitleColor, subtitleColor.a * uSubtitleAlpha);
                        }
                    }
                }
                
                // --- 6. 添加扫光效果 ---
                if (uSweepLightIntensity > 0.0) {
                    vec3 lightEffect = sweepLight(vTextureCoord, uTime, uSweepLightWidth, uSweepLightAlpha, uSweepLightDirection);
                    baseColor.rgb += lightEffect;
                }
                
                // 最终安全检查：确保输出不是黑屏
                vec3 finalColor = baseColor.rgb;
                float colorSum = dot(finalColor, vec3(1.0));
                if (colorSum < 0.001) {
                    // 如果所有处理后的颜色都接近黑色，回退到原始纹理采样
                    finalColor = texture(sTexture, vTextureCoord).rgb;
                }
                
                fragColor = vec4(finalColor, baseColor.a);
            }
        """
    }
    
    // 画中画相关
    private var pipEnabled = false
    private var pipTextureId = 0
    private var pipAlpha = 0.04f  // 设置透明度为0.04
    private var pipRect = floatArrayOf(0f, 0f, 1f, 1f) // x, y, width, height (全屏显示)
    
    // 贴纸相关
    private var stickerEnabled = false
    private var stickerTextureId = 0
    private val stickerBitmaps = mutableListOf<Bitmap>()
    private val stickerFrameDelays = mutableListOf<Int>()
    private var stickerFrameIndex = 0
    private var stickerAnimationTime = 0L
    private var currentStickerFrame = 0
    private var stickerFrameTime = 0L
    private val stickerFrameDuration = 100L // 100ms per frame
    
    // 边框相关
    private var borderEnabled = false
    private var borderTextureId = 0
    private var borderBitmap: Bitmap? = null
    
    // 水印相关
    private var watermarkEnabled = false
    private var watermarkTextureId = 0
    private var watermarkBitmap: Bitmap? = null
    private var currentFrameIndex = 0
    private val watermarkFrameIndex = 24  // 只在第24帧显示水印
    
    // 扫光相关
    private var sweepLightEnabled = false
    private var sweepLightIntensity = 0.1f
    private var sweepLightWidth = 0.2f        // 扫光宽度 (0.1 - 1.0)
    private var sweepLightAlpha = 1.0f        // 扫光透明度 (0.0 - 1.0)
    private var sweepLightDirection = floatArrayOf(1.0f, 1.0f)  // 扫光方向向量 (右下方向)
    private var startTime = System.currentTimeMillis()
    
    // 字幕相关
    private var subtitleEnabled = false
    private var subtitleData: SubtitleData? = null
    private var subtitleTextureId = 0
    private var subtitleBitmap: Bitmap? = null
    private var currentVideoTimeMs: Long = 0L
    
    // LUT滤镜相关
    private var lutEnabled = false
    private var lutTextureId = 0
    private var lutIntensity = 1.0f
    private var gpuVendor = ""
    private var isNonQualcommGpu = false  // 是否为非高通GPU
    
    // 着色器句柄
    private var pipProgramHandle = 0
    private var effectProgramHandle = 0
    
    // uniform 位置
    private var pipAlphaHandle = 0
    private var pipRectHandle = 0
    private var backgroundTextureHandle = 0
    private var foregroundTextureHandle = 0
    
    private var stickerTextureHandle = 0
    private var borderTextureHandle = 0
    private var watermarkTextureHandle = 0
    private var currentFrameIndexHandle = 0
    private var watermarkFrameIndexHandle = 0
    private var timeHandle = 0
    private var resolutionHandle = 0
    private var stickerAlphaHandle = 0
    private var borderAlphaHandle = 0
    private var watermarkAlphaHandle = 0
    private var sweepLightIntensityHandle = 0
    private var sweepLightWidthHandle = 0
    private var sweepLightAlphaHandle = 0
    private var sweepLightDirectionHandle = 0
    private var stickerSizeHandle = 0
    
    // LUT uniform handles
    private var lutTextureHandle = 0
    private var lutEnabledHandle = 0
    private var lutIntensityHandle = 0
    
    // 字幕uniform handles
    private var subtitleTextureHandle = 0
    private var subtitleAlphaHandle = 0
    private var subtitleRectHandle = 0
    
    // FBO 相关
    private var fboIdA = 0
    private var fboTextureIdA = 0
    private var fboIdB = 0
    private var fboTextureIdB = 0
    
    // 效果着色器程序相关的句柄
    private var effectPositionHandle = 0
    private var effectTextureCoordHandle = 0
    private var effectMvpMatrixHandle = 0
    private var effectStMatrixHandle = 0
    private var effectSourceTextureHandle = 0
    
    // VAO handles for custom programs
    private var vaoPip = 0
    private var vaoEffect = 0

    override fun initGL() {
        super.initGL()
        
        Log.d(TAG, "EffectRenderer initGL 开始 - pipEnabled: $pipEnabled")
        
        // 检测GPU厂商，用于兼容性处理
        detectGpuVendor()
        
        // 总是初始化画中画程序，因为启用状态可能在后续改变
        initPipProgram()
        
        // 初始化特效程序
        initEffectProgram()
        
        // Create and configure VAOs for the custom programs in this class
        val vaos = IntArray(2)
        GLES30.glGenVertexArrays(2, vaos, 0)
        vaoPip = vaos[0]
        vaoEffect = vaos[1]

        // Configure vaoPip
        GLES30.glBindVertexArray(vaoPip)
        GLES30.glBindBuffer(GLES30.GL_ARRAY_BUFFER, vertexVboId)
        GLES30.glEnableVertexAttribArray(0)
        GLES30.glVertexAttribPointer(0, 2, GLES30.GL_FLOAT, false, 0, 0)
        GLES30.glBindBuffer(GLES30.GL_ARRAY_BUFFER, textureVboId)
        GLES30.glEnableVertexAttribArray(1)
        GLES30.glVertexAttribPointer(1, 2, GLES30.GL_FLOAT, false, 0, 0)

        // Configure vaoEffect
        GLES30.glBindVertexArray(vaoEffect)
        GLES30.glBindBuffer(GLES30.GL_ARRAY_BUFFER, vertexVboId)
        GLES30.glEnableVertexAttribArray(0)
        GLES30.glVertexAttribPointer(0, 2, GLES30.GL_FLOAT, false, 0, 0)
        GLES30.glBindBuffer(GLES30.GL_ARRAY_BUFFER, textureVboId)
        GLES30.glEnableVertexAttribArray(1)
        GLES30.glVertexAttribPointer(1, 2, GLES30.GL_FLOAT, false, 0, 0)

        GLES30.glBindVertexArray(0)
        GLES30.glBindBuffer(GLES30.GL_ARRAY_BUFFER, 0)

        // 创建纹理
        createEffectTextures()
    }

    /**
     * 设置视口大小并创建 FBO
     */
    override fun setViewportSize(width: Int, height: Int) {
        super.setViewportSize(width, height)
        
        // 创建 FBO
        try {
            createFBO()
        } catch (e: Exception) {
            Log.e(TAG, "Failed to create FBO", e)
            throw e
        }
    }
    
    private fun initPipProgram() {
        val vertexShader = loadShader(GLES30.GL_VERTEX_SHADER, PIP_VERTEX_SHADER)
        val fragmentShader = loadShader(GLES30.GL_FRAGMENT_SHADER, PIP_FRAGMENT_SHADER)
        
        pipProgramHandle = GLES30.glCreateProgram()
        GLES30.glAttachShader(pipProgramHandle, vertexShader)
        GLES30.glAttachShader(pipProgramHandle, fragmentShader)

        // 绑定属性位置
        GLES30.glBindAttribLocation(pipProgramHandle, 0, "aPosition")
        GLES30.glBindAttribLocation(pipProgramHandle, 1, "aTextureCoord")

        GLES30.glLinkProgram(pipProgramHandle)
        
        // 检查链接状态
        val linkStatus = IntArray(1)
        GLES30.glGetProgramiv(pipProgramHandle, GLES30.GL_LINK_STATUS, linkStatus, 0)
        if (linkStatus[0] != GLES30.GL_TRUE) {
            val log = GLES30.glGetProgramInfoLog(pipProgramHandle)
            Log.e(TAG, "画中画程序链接失败: $log")
            GLES30.glDeleteProgram(pipProgramHandle)
            pipProgramHandle = 0
            throw RuntimeException("画中画程序链接失败: $log")
        }
        
        // 获取 uniform 位置
        pipAlphaHandle = GLES30.glGetUniformLocation(pipProgramHandle, "uPipAlpha")
        pipRectHandle = GLES30.glGetUniformLocation(pipProgramHandle, "uPipRect")
        backgroundTextureHandle = GLES30.glGetUniformLocation(pipProgramHandle, "sBackgroundTexture")
        foregroundTextureHandle = GLES30.glGetUniformLocation(pipProgramHandle, "sForegroundTexture")
        
        Log.d(TAG, "画中画程序初始化成功, 程序句柄: $pipProgramHandle")
        Log.d(TAG, "Uniform 位置 - Alpha: $pipAlphaHandle, Rect: $pipRectHandle, BgTexture: $backgroundTextureHandle, FgTexture: $foregroundTextureHandle")
        
        // 清理着色器
        GLES30.glDeleteShader(vertexShader)
        GLES30.glDeleteShader(fragmentShader)
    }
    
    private fun initEffectProgram() {
        val vertexShader = loadShader(GLES30.GL_VERTEX_SHADER, GLVideoRenderer.VERTEX_SHADER)
        val fragmentShader = loadShader(GLES30.GL_FRAGMENT_SHADER, EFFECT_FRAGMENT_SHADER)
        
        effectProgramHandle = GLES30.glCreateProgram().also {
            GLES30.glAttachShader(it, vertexShader)
            GLES30.glAttachShader(it, fragmentShader)

            // **FIX**: Bind attribute locations before linking
            GLES30.glBindAttribLocation(it, 0, "aPosition")
            GLES30.glBindAttribLocation(it, 1, "aTextureCoord")

            GLES30.glLinkProgram(it)
        }
        
        // 获取 uniform 和 attribute 位置
        effectPositionHandle = GLES30.glGetAttribLocation(effectProgramHandle, "aPosition")
        effectTextureCoordHandle = GLES30.glGetAttribLocation(effectProgramHandle, "aTextureCoord")
        effectMvpMatrixHandle = GLES30.glGetUniformLocation(effectProgramHandle, "uMVPMatrix")
        effectStMatrixHandle = GLES30.glGetUniformLocation(effectProgramHandle, "uSTMatrix")
        effectSourceTextureHandle = GLES30.glGetUniformLocation(effectProgramHandle, "sTexture")
        stickerTextureHandle = GLES30.glGetUniformLocation(effectProgramHandle, "sStickerTexture")
        borderTextureHandle = GLES30.glGetUniformLocation(effectProgramHandle, "sBorderTexture")
        timeHandle = GLES30.glGetUniformLocation(effectProgramHandle, "uTime")
        resolutionHandle = GLES30.glGetUniformLocation(effectProgramHandle, "uResolution")
        stickerAlphaHandle = GLES30.glGetUniformLocation(effectProgramHandle, "uStickerAlpha")
        borderAlphaHandle = GLES30.glGetUniformLocation(effectProgramHandle, "uBorderAlpha")
        watermarkAlphaHandle = GLES30.glGetUniformLocation(effectProgramHandle, "uWatermarkAlpha")
        watermarkTextureHandle = GLES30.glGetUniformLocation(effectProgramHandle, "sWatermarkTexture")
        currentFrameIndexHandle = GLES30.glGetUniformLocation(effectProgramHandle, "uCurrentFrameIndex")
        watermarkFrameIndexHandle = GLES30.glGetUniformLocation(effectProgramHandle, "uWatermarkFrameIndex")
        sweepLightIntensityHandle = GLES30.glGetUniformLocation(effectProgramHandle, "uSweepLightIntensity")
        sweepLightWidthHandle = GLES30.glGetUniformLocation(effectProgramHandle, "uSweepLightWidth")
        sweepLightAlphaHandle = GLES30.glGetUniformLocation(effectProgramHandle, "uSweepLightAlpha")
        sweepLightDirectionHandle = GLES30.glGetUniformLocation(effectProgramHandle, "uSweepLightDirection")
        stickerSizeHandle = GLES30.glGetUniformLocation(effectProgramHandle, "uStickerSize")
        
        // Get LUT uniform locations
        lutTextureHandle = GLES30.glGetUniformLocation(effectProgramHandle, "sLutTexture")
        lutEnabledHandle = GLES30.glGetUniformLocation(effectProgramHandle, "uLutEnabled")
        lutIntensityHandle = GLES30.glGetUniformLocation(effectProgramHandle, "uLutIntensity")
        
        // Get subtitle uniform locations
        subtitleTextureHandle = GLES30.glGetUniformLocation(effectProgramHandle, "sSubtitleTexture")
        subtitleAlphaHandle = GLES30.glGetUniformLocation(effectProgramHandle, "uSubtitleAlpha")
        subtitleRectHandle = GLES30.glGetUniformLocation(effectProgramHandle, "uSubtitleRect")
    }
    
    private fun createFBO() {
        Log.d(TAG, "Creating FBOs with size: ${viewportWidth}x${viewportHeight}")
        
        if (viewportWidth <= 0 || viewportHeight <= 0) {
            throw IllegalStateException("Invalid viewport size: ${viewportWidth}x${viewportHeight}")
        }

        // 创建两个 FBO 用于 ping-pong 渲染
        val fbos = IntArray(2)
        val textures = IntArray(2)
        GLES30.glGenFramebuffers(2, fbos, 0)
        GLES30.glGenTextures(2, textures, 0)
        
        fboIdA = fbos[0]
        fboTextureIdA = textures[0]
        fboIdB = fbos[1]
        fboTextureIdB = textures[1]
        
        // 配置 FBO A
        configureFBO(fboIdA, fboTextureIdA)
        // 配置 FBO B
        configureFBO(fboIdB, fboTextureIdB)

        GLES30.glBindFramebuffer(GLES30.GL_FRAMEBUFFER, 0)
    }

    private fun configureFBO(fboId: Int, textureId: Int) {
        GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, textureId)
        GLES30.glTexImage2D(
            GLES30.GL_TEXTURE_2D, 0, GLES30.GL_RGBA8, viewportWidth, viewportHeight,
            0, GLES30.GL_RGBA, GLES30.GL_UNSIGNED_BYTE, null
        )
        GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_MIN_FILTER, GLES30.GL_LINEAR)
        GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_MAG_FILTER, GLES30.GL_LINEAR)
        GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, 0)

        GLES30.glBindFramebuffer(GLES30.GL_FRAMEBUFFER, fboId)
        GLES30.glFramebufferTexture2D(
            GLES30.GL_FRAMEBUFFER, GLES30.GL_COLOR_ATTACHMENT0,
            GLES30.GL_TEXTURE_2D, textureId, 0
        )

        if (GLES30.glCheckFramebufferStatus(GLES30.GL_FRAMEBUFFER) != GLES30.GL_FRAMEBUFFER_COMPLETE) {
            throw RuntimeException("Framebuffer is not complete!")
        }
    }
    
    private fun createEffectTextures() {
        Log.d(TAG, "开始创建特效纹理...")
        
        // 总是创建贴纸纹理，即使当前未启用（启用状态可能动态变化）
        if (stickerTextureId == 0) {
            Log.d(TAG, "创建贴纸纹理...")
            val textures = IntArray(1)
            GLES30.glGenTextures(1, textures, 0)
            stickerTextureId = textures[0]
            
            GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, stickerTextureId)
            GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_MIN_FILTER, GLES30.GL_LINEAR)
            GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_MAG_FILTER, GLES30.GL_LINEAR)
            GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_WRAP_S, GLES30.GL_CLAMP_TO_EDGE)
            GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_WRAP_T, GLES30.GL_CLAMP_TO_EDGE)
            GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, 0)
            
            Log.d(TAG, "贴纸纹理创建成功: $stickerTextureId")
        } else {
            Log.d(TAG, "贴纸纹理已存在: $stickerTextureId")
        }
        
        // 总是创建边框纹理，即使当前未启用
        if (borderTextureId == 0) {
            Log.d(TAG, "创建边框纹理...")
            val textures = IntArray(1)
            GLES30.glGenTextures(1, textures, 0)
            borderTextureId = textures[0]
            
            GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, borderTextureId)
            GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_MIN_FILTER, GLES30.GL_LINEAR)
            GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_MAG_FILTER, GLES30.GL_LINEAR)
            GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_WRAP_S, GLES30.GL_CLAMP_TO_EDGE)
            GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_WRAP_T, GLES30.GL_CLAMP_TO_EDGE)
            GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, 0)
            
            Log.d(TAG, "边框纹理创建成功: $borderTextureId")
        } else {
            Log.d(TAG, "边框纹理已存在: $borderTextureId")
        }
        
        // 总是创建水印纹理，即使当前未启用
        if (watermarkTextureId == 0) {
            Log.d(TAG, "创建水印纹理...")
            val textures = IntArray(1)
            GLES30.glGenTextures(1, textures, 0)
            watermarkTextureId = textures[0]
            
            GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, watermarkTextureId)
            GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_MIN_FILTER, GLES30.GL_LINEAR)
            GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_MAG_FILTER, GLES30.GL_LINEAR)
            GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_WRAP_S, GLES30.GL_CLAMP_TO_EDGE)
            GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_WRAP_T, GLES30.GL_CLAMP_TO_EDGE)
            GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, 0)
            
            Log.d(TAG, "水印纹理创建成功: $watermarkTextureId")
        } else {
            Log.d(TAG, "水印纹理已存在: $watermarkTextureId")
        }
        
        // 创建LUT纹理
        if (lutTextureId == 0) {
            val textures = IntArray(1)
            GLES30.glGenTextures(1, textures, 0)
            lutTextureId = textures[0]
            GLES30.glBindTexture(GLES30.GL_TEXTURE_3D, lutTextureId)
            GLES30.glTexParameteri(GLES30.GL_TEXTURE_3D, GLES30.GL_TEXTURE_MIN_FILTER, GLES30.GL_LINEAR)
            GLES30.glTexParameteri(GLES30.GL_TEXTURE_3D, GLES30.GL_TEXTURE_MAG_FILTER, GLES30.GL_LINEAR)
            GLES30.glTexParameteri(GLES30.GL_TEXTURE_3D, GLES30.GL_TEXTURE_WRAP_S, GLES30.GL_CLAMP_TO_EDGE)
            GLES30.glTexParameteri(GLES30.GL_TEXTURE_3D, GLES30.GL_TEXTURE_WRAP_T, GLES30.GL_CLAMP_TO_EDGE)
            GLES30.glTexParameteri(GLES30.GL_TEXTURE_3D, GLES30.GL_TEXTURE_WRAP_R, GLES30.GL_CLAMP_TO_EDGE)
            GLES30.glBindTexture(GLES30.GL_TEXTURE_3D, 0)
            Log.d(TAG, "LUT 3D纹理创建成功: $lutTextureId")
        }
        
        Log.d(TAG, "特效纹理创建完成 - 贴纸ID: $stickerTextureId, 边框ID: $borderTextureId, 水印ID: $watermarkTextureId")
    }
    
    /**
     * 设置效果启用状态 - 修复：添加详细的状态验证和日志
     */
    fun setEffectsEnabled(
        pip: Boolean = false,
        sticker: Boolean = false,
        border: Boolean = false,
        watermark: Boolean = false,
        sweepLight: Boolean = false,
        subtitle: Boolean = false
    ) {
        Log.d(TAG, "设置效果启用状态 - 请求: 画中画=$pip, 贴纸=$sticker, 边框=$border, 水印=$watermark, 扫光=$sweepLight, 字幕=$subtitle")

        // 画中画状态
        pipEnabled = pip
        Log.d(TAG, "画中画效果: ${if (pipEnabled) "启用" else "禁用"}")

        // 贴纸状态验证 - 详细诊断
        Log.d(TAG, "贴纸资源状态检查 - Bitmaps数量: ${stickerBitmaps.size}, 纹理ID: $stickerTextureId")
        val stickerBitmapsOk = stickerBitmaps.isNotEmpty()
        val stickerTextureOk = stickerTextureId != 0
        val stickerResourcesAvailable = stickerBitmapsOk && stickerTextureOk
        stickerEnabled = sticker && stickerResourcesAvailable
        
        if (sticker) {
            if (stickerResourcesAvailable) {
                Log.d(TAG, "贴纸效果: 启用 (资源数量: ${stickerBitmaps.size}, 纹理ID: $stickerTextureId)")
            } else {
                Log.w(TAG, "贴纸效果: 请求启用但资源不可用")
                Log.w(TAG, "  - Bitmaps检查: ${if (stickerBitmapsOk) "✓" else "✗"} (数量: ${stickerBitmaps.size})")
                Log.w(TAG, "  - 纹理检查: ${if (stickerTextureOk) "✓" else "✗"} (ID: $stickerTextureId)")
            }
        } else {
            Log.d(TAG, "贴纸效果: 禁用")
        }
        
        // 边框状态验证
        val borderResourcesAvailable = borderBitmap != null && borderTextureId != 0
        borderEnabled = border && borderResourcesAvailable

        if (border) {
            if (borderResourcesAvailable) {
                val bitmap = borderBitmap!!
                Log.d(TAG, "边框效果: 启用 (资源尺寸: ${bitmap.width}x${bitmap.height}, 纹理ID: $borderTextureId)")
            } else {
                Log.w(TAG, "边框效果: 请求启用但资源不可用 (Bitmap: ${borderBitmap != null}, 纹理ID: $borderTextureId)")
            }
        } else {
            Log.d(TAG, "边框效果: 禁用")
        }
        
        // 水印状态验证
        val watermarkResourcesAvailable = watermarkBitmap != null && watermarkTextureId != 0
        watermarkEnabled = watermark && watermarkResourcesAvailable

        if (watermark) {
            if (watermarkResourcesAvailable) {
                val bitmap = watermarkBitmap!!
                Log.d(TAG, "水印效果: 启用 (资源尺寸: ${bitmap.width}x${bitmap.height}, 纹理ID: $watermarkTextureId)")
            } else {
                Log.w(TAG, "水印效果: 请求启用但资源不可用 (Bitmap: ${watermarkBitmap != null}, 纹理ID: $watermarkTextureId)")
            }
        } else {
            Log.d(TAG, "水印效果: 禁用")
        }
        
        // 扫光效果
        sweepLightEnabled = sweepLight
        Log.d(TAG, "扫光效果: ${if (sweepLightEnabled) "启用" else "禁用"}")
        
        // 字幕效果
        subtitleEnabled = subtitle && subtitleData != null
        Log.d(TAG, "字幕效果: ${if (subtitleEnabled) "启用" else "禁用"}")
        
        // LUT滤镜状态在加载时设置
        
        Log.d(TAG, "最终效果状态 - 画中画: $pipEnabled, 贴纸: $stickerEnabled, 边框: $borderEnabled, 水印: $watermarkEnabled, 扫光: $sweepLightEnabled, 字幕: $subtitleEnabled")
    }
    
    /**
     * 设置字幕数据
     */
    fun setSubtitleData(data: SubtitleData) {
        subtitleData = data
        Log.d(TAG, "设置字幕数据: ${data.subtitles.size}条字幕")
        Log.d(TAG, "字体配置: 颜色=${data.fontDefault.color}, 本地字体=${data.fontDefault.localFont}")
        data.fontDefault.outline1?.let { outline ->
            Log.d(TAG, "描边配置: 颜色=${outline.color}, 宽度=${outline.width}")
        }
    }
    
    /**
     * 设置当前视频时间（用于字幕同步）
     */
    fun setCurrentVideoTime(timeMs: Long) {
        currentVideoTimeMs = timeMs
    }
    
    /**
     * 设置当前帧索引（用于水印显示控制）
     */
    fun setCurrentFrameIndex(frameIndex: Int) {
        currentFrameIndex = frameIndex
    }
    
    /**
     * 设置画中画参数
     */
    fun setPipParams(alpha: Float = 0.5f, x: Float = 0.25f, y: Float = 0.25f, 
                     width: Float = 0.5f, height: Float = 0.5f) {
        pipAlpha = alpha
        pipRect = floatArrayOf(x, y, width, height)
    }
    
    /**
     * 设置扫光效果参数
     * @param intensity 扫光强度 (0.0 - 1.0)
     * @param width 扫光宽度 (0.1 - 1.0)，值越小扫光越细
     * @param alpha 扫光透明度 (0.0 - 1.0)
     * @param directionX 扫光方向X分量 (-1.0 - 1.0)
     * @param directionY 扫光方向Y分量 (-1.0 - 1.0)
     */
    fun setSweepLightParams(
        intensity: Float = 0.3f,
        width: Float = 0.2f,
        alpha: Float = 1.0f,
        directionX: Float = 1.0f,
        directionY: Float = 1.0f
    ) {
        sweepLightIntensity = intensity.coerceIn(0.0f, 1.0f)
        sweepLightWidth = width.coerceIn(0.1f, 1.0f)
        sweepLightAlpha = alpha.coerceIn(0.0f, 1.0f)
        sweepLightDirection = floatArrayOf(directionX, directionY)
        
        Log.d(TAG, "扫光参数设置 - 强度: $sweepLightIntensity, 宽度: $sweepLightWidth, 透明度: $sweepLightAlpha, 方向: (${directionX}, ${directionY})")
    }
    
    /**
     * 使用预设方向设置扫光效果参数
     * @param intensity 扫光强度 (0.0 - 1.0)
     * @param width 扫光宽度 (0.1 - 1.0)，值越小扫光越细
     * @param alpha 扫光透明度 (0.0 - 1.0)
     * @param direction 预设的扫光方向，使用 SweepDirection 中的常量
     */
    fun setSweepLightParams(
        intensity: Float = 0.3f,
        width: Float = 0.2f,
        alpha: Float = 1.0f,
        direction: FloatArray
    ) {
        setSweepLightParams(intensity, width, alpha, direction[0], direction[1])
    }
    
    /**
     * 检测GPU厂商，用于兼容性处理
     */
    private fun detectGpuVendor() {
        try {
            gpuVendor = GLES30.glGetString(GLES30.GL_VENDOR)?.lowercase() ?: ""
            val renderer = GLES30.glGetString(GLES30.GL_RENDERER)?.lowercase() ?: ""
            val version = GLES30.glGetString(GLES30.GL_VERSION) ?: ""
            
            // 检测非高通GPU（华为、三星、Mali等）
            isNonQualcommGpu = when {
                gpuVendor.contains("arm") -> true          // Mali GPU (华为、三星等)
                gpuVendor.contains("vivante") -> true      // Vivante GPU
                gpuVendor.contains("intel") -> true        // Intel GPU
                renderer.contains("mali") -> true          // Mali GPU
                renderer.contains("adreno").not() -> true  // 非Adreno (高通)
                else -> false
            }
            
            Log.i(TAG, "GPU信息检测:")
            Log.i(TAG, "  厂商: $gpuVendor")
            Log.i(TAG, "  渲染器: $renderer")
            Log.i(TAG, "  版本: $version")
            Log.i(TAG, "  非高通GPU: $isNonQualcommGpu")
            
        } catch (e: Exception) {
            Log.e(TAG, "GPU厂商检测失败", e)
            isNonQualcommGpu = true  // 默认假设为非高通，使用更兼容的格式
        }
    }
    
    /**
     * 加载并设置3D LUT滤镜
     */
    fun loadLut(filePath: String?, intensity: Float = 1.0f) {
        if (filePath.isNullOrEmpty()) {
            lutEnabled = false
            Log.d(TAG, "LUT文件路径为空，禁用LUT滤镜")
            return
        }

        try {
            Log.d(TAG, "从文件路径加载LUT: $filePath")
            val lutData = parseCubeFileeTo3DLUT(filePath)
            
            if (lutData == null) {
                lutEnabled = false
                Log.e(TAG, "无法从 $filePath 解析LUT数据")
                return
            }

            // 验证LUT数据有效性
            if (lutData.lutData.isEmpty() || lutData.size <= 0) {
                lutEnabled = false
                Log.e(TAG, "LUT数据无效: size=${lutData.size}, dataSize=${lutData.lutData.size}")
                return
            }

            GLES30.glBindTexture(GLES30.GL_TEXTURE_3D, lutTextureId)
            val buffer = ByteBuffer.allocateDirect(lutData.lutData.size * 4)
                .order(ByteOrder.nativeOrder())
                .asFloatBuffer()
                .put(lutData.lutData)
                .apply { position(0) }
            
            // 根据GPU厂商选择合适的内部格式，兼容非高通芯片
            val internalFormat = if (isNonQualcommGpu) {
                GLES30.GL_RGB16F  // 华为、三星、Mali等GPU使用16位浮点格式
            } else {
                GLES30.GL_RGB     // 高通Adreno GPU使用标准格式
            }
            
            Log.d(TAG, "使用3D纹理内部格式: ${if (isNonQualcommGpu) "GL_RGB16F" else "GL_RGB"} (非高通GPU: $isNonQualcommGpu)")
            
            GLES30.glTexImage3D(
                GLES30.GL_TEXTURE_3D, 0, internalFormat,
                lutData.size, lutData.size, lutData.size, 0,
                GLES30.GL_RGB, GLES30.GL_FLOAT, buffer
            )
            
            // 检查GL错误
            val error = GLES30.glGetError()
            if (error != GLES30.GL_NO_ERROR) {
                Log.e(TAG, "3D纹理上传失败, GL错误: $error")
                lutEnabled = false
                GLES30.glBindTexture(GLES30.GL_TEXTURE_3D, 0)
                return
            }
            
            GLES30.glBindTexture(GLES30.GL_TEXTURE_3D, 0)
            
            lutEnabled = true
            lutIntensity = intensity.coerceIn(0.0f, 1.0f)
            Log.d(TAG, "3D LUT加载成功: $filePath, 强度: $lutIntensity, size: ${lutData.size}x${lutData.size}x${lutData.size}")

        } catch (e: Exception) {
            lutEnabled = false
            Log.e(TAG, "加载3D LUT失败: $filePath", e)
        }
    }
    
    /**
     * 更新贴纸纹理
     */
    private fun updateStickerTexture(bitmap: Bitmap) {
        if (stickerTextureId == 0) {
            Log.w(TAG, "贴纸纹理ID无效，跳过更新")
            return
        }
        
        GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, stickerTextureId)
        GLUtils.texImage2D(GLES30.GL_TEXTURE_2D, 0, bitmap, 0)
        GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_MIN_FILTER, GLES30.GL_LINEAR)
        GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_MAG_FILTER, GLES30.GL_LINEAR)
        GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_WRAP_S, GLES30.GL_CLAMP_TO_EDGE)
        GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_WRAP_T, GLES30.GL_CLAMP_TO_EDGE)
        GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, 0)
        
        checkGLError("updateStickerTexture")
    }



    /**
     * 从本地文件加载贴纸帧
     */
    suspend fun loadStickerFramesFromFile(filePath: String) {
        val file = File(filePath)
        if (!file.exists() || !file.canRead()) {
            Log.w(TAG, "Sticker file not found or not readable: $filePath, disabling sticker effect.")
            stickerEnabled = false
            return
        }

        val bitmaps: List<Bitmap> = suspendCancellableCoroutine { continuation ->
            val target = object : CustomTarget<GifDrawable>() {
                override fun onResourceReady(resource: GifDrawable, transition: Transition<in GifDrawable>?) {
                    Dispatchers.IO.dispatch(continuation.context) {
                        try {
                            // --- Start of Reflection Code ---
                            val gifState = resource.constantState
                            if (gifState == null) {
                                if (continuation.isActive) continuation.resume(emptyList())
                                return@dispatch
                            }

                            val frameLoaderField: Field = gifState.javaClass.getDeclaredField("frameLoader")
                            frameLoaderField.isAccessible = true
                            val frameLoader = frameLoaderField.get(gifState)

                            val gifDecoderField: Field = frameLoader.javaClass.getDeclaredField("gifDecoder")
                            gifDecoderField.isAccessible = true
                            val decoder = gifDecoderField.get(frameLoader) as com.bumptech.glide.gifdecoder.GifDecoder
                            // --- End of Reflection Code ---

                            val frames = mutableListOf<Bitmap>()
                            val delays = mutableListOf<Int>()

                            (0 until decoder.frameCount).map {
                                synchronized(decoder) {
                                    decoder.advance()
                                    delays.add(decoder.getDelay(decoder.getCurrentFrameIndex()).coerceAtLeast(16))
                                    decoder.nextFrame?.let { frameBitmap ->
                                        val copiedBitmap = frameBitmap.copy(Bitmap.Config.ARGB_8888, false)
                                        val matrix = GraphicsMatrix().apply { postScale(1f, -1f) }
                                        val flippedBitmap = Bitmap.createBitmap(copiedBitmap, 0, 0, copiedBitmap.width, copiedBitmap.height, matrix, true)
                                        copiedBitmap.recycle()
                                        frames.add(flippedBitmap)
                                    }
                                }
                            }

                            stickerFrameDelays.clear()
                            stickerFrameDelays.addAll(delays)
                            if (continuation.isActive) continuation.resume(frames)
                        } catch (e: Exception) {
                            Log.e(TAG, "Failed to extract gif frames from file", e)
                            if (continuation.isActive) continuation.resume(emptyList())
                        }
                    }
                }

                override fun onLoadCleared(placeholder: Drawable?) {
                    if (continuation.isActive) continuation.resume(emptyList())
                }

                override fun onLoadFailed(errorDrawable: Drawable?) {
                    Log.e(TAG, "Failed to load sticker from file: $filePath")
                    if (continuation.isActive) continuation.resume(emptyList())
                }
            }

            Glide.with(context)
                .asGif()
                .load(file)
                .into(target)
        }

        // Back on GL thread
        stickerBitmaps.forEach { it.recycle() }
        stickerBitmaps.clear()
        stickerBitmaps.addAll(bitmaps)

        if (stickerBitmaps.isNotEmpty()) {
            if (stickerTextureId == 0) {
                Log.d(TAG, "贴纸纹理ID为0，调用createEffectTextures")
                createEffectTextures()
            }
            updateStickerTexture(stickerBitmaps[0])
            Log.d(TAG, "Sticker frames loaded from file: $filePath, 帧数: ${stickerBitmaps.size}")
            Log.d(TAG, "贴纸纹理ID: $stickerTextureId")
        } else {
            Log.w(TAG, "贴纸帧加载失败 - stickerBitmaps为空")
            stickerEnabled = false
        }
    }

    /**
     * 从本地文件加载边框图片
     */
    suspend fun loadBorderImageFromFile(filePath: String) {
        val file = File(filePath)
        if (!file.exists() || !file.canRead()) {
            Log.w(TAG, "Border file not found or not readable: $filePath, disabling border effect.")
            borderEnabled = false
            return
        }

        val loadedBitmap = withContext(Dispatchers.IO) {
            try {
                FileInputStream(file).use { inputStream ->
                    val originalBitmap = BitmapFactory.decodeStream(inputStream)
                    val matrix = GraphicsMatrix().apply { postScale(1f, -1f) }
                    Bitmap.createBitmap(originalBitmap, 0, 0, originalBitmap.width, originalBitmap.height, matrix, true)
                        .also { originalBitmap.recycle() }
                }
            } catch (e: Exception) {
                Log.e(TAG, "Failed to load border image from file", e)
                null
            }
        }

        // Back on GL thread
        borderBitmap?.recycle()
        borderBitmap = loadedBitmap
        
        borderBitmap?.let {
            if (borderTextureId == 0) {
                Log.d(TAG, "边框纹理ID为0，调用createEffectTextures")
                createEffectTextures()
            }
            updateBorderTexture(it)
            Log.d(TAG, "Border image loaded from file: $filePath, 尺寸: ${it.width}x${it.height}")
            Log.d(TAG, "边框纹理ID: $borderTextureId")
        } ?: run {
            Log.w(TAG, "边框图片从文件加载失败 - borderBitmap为null")
            borderEnabled = false
        }
    }
    
    /**
     * 从本地文件加载水印图片
     */
    suspend fun loadWatermarkImageFromFile(filePath: String) {
        val file = File(filePath)
        if (!file.exists() || !file.canRead()) {
            Log.w(TAG, "Watermark file not found or not readable: $filePath, disabling watermark effect.")
            watermarkEnabled = false
            return
        }

        val loadedBitmap = withContext(Dispatchers.IO) {
            try {
                FileInputStream(file).use { inputStream ->
                    val originalBitmap = BitmapFactory.decodeStream(inputStream)
                    val matrix = GraphicsMatrix().apply { postScale(1f, -1f) }
                    Bitmap.createBitmap(originalBitmap, 0, 0, originalBitmap.width, originalBitmap.height, matrix, true)
                        .also { originalBitmap.recycle() }
                }
            } catch (e: Exception) {
                Log.e(TAG, "Failed to load watermark image from file", e)
                null
            }
        }

        // Back on GL thread
        watermarkBitmap?.recycle()
        watermarkBitmap = loadedBitmap
        
        watermarkBitmap?.let {
            if (watermarkTextureId == 0) {
                Log.d(TAG, "水印纹理ID为0，调用createEffectTextures")
                createEffectTextures()
            }
            updateWatermarkTexture(it)
            Log.d(TAG, "Watermark image loaded from file: $filePath, 尺寸: ${it.width}x${it.height}")
            Log.d(TAG, "水印纹理ID: $watermarkTextureId")
        } ?: run {
            Log.w(TAG, "水印图片从文件加载失败 - watermarkBitmap为null")
            watermarkEnabled = false
        }
    }


    
    /**
     * 渲染一帧并应用特效 (Ping-Pong 方式)
     */
    fun drawFrameWithEffects(backgroundTextureId: Int, foregroundTextureId: Int = 0): Int {
        var currentInputTexture = backgroundTextureId
        var isExternal = true
        var targetFboId = fboIdA
        var resultTextureId = fboTextureIdA

        GLES30.glBindFramebuffer(GLES30.GL_FRAMEBUFFER, targetFboId)
        GLES30.glViewport(0, 0, viewportWidth, viewportHeight)
        GLES30.glClear(GLES30.GL_COLOR_BUFFER_BIT)

        if (pipEnabled && foregroundTextureId != 0) {
            drawPipFrame(currentInputTexture, foregroundTextureId)
        } else {
            drawFrame(currentInputTexture, true)
        }
        
        currentInputTexture = resultTextureId
        isExternal = false
        
        // --- Pass 2: FBO A -> FBO B (应用特效) ---
        if (stickerEnabled || borderEnabled || watermarkEnabled || sweepLightEnabled || lutEnabled || subtitleEnabled) {
            targetFboId = fboIdB
            resultTextureId = fboTextureIdB

            GLES30.glBindFramebuffer(GLES30.GL_FRAMEBUFFER, targetFboId)
            GLES30.glViewport(0, 0, viewportWidth, viewportHeight)
            GLES30.glClear(GLES30.GL_COLOR_BUFFER_BIT)
            
            drawEffects(currentInputTexture)

            currentInputTexture = resultTextureId
        }
        
        // 所有绘制完成后，解绑 FBO
        GLES30.glBindFramebuffer(GLES30.GL_FRAMEBUFFER, 0)

        return currentInputTexture
    }
    
    private fun drawEffects(inputTexture: Int) {
        GLES30.glBindVertexArray(vaoEffect)
        GLES30.glUseProgram(effectProgramHandle)
        checkGLError("glUseProgram in drawEffects")

        val identityMatrix = FloatArray(16)
        android.opengl.Matrix.setIdentityM(identityMatrix, 0)
        GLES30.glUniformMatrix4fv(effectStMatrixHandle, 1, false, identityMatrix, 0)
        
        val effectMvpMatrix = mvpMatrix.clone()

        // Bind effect textures
        if (stickerEnabled && stickerBitmaps.isNotEmpty() && stickerFrameDelays.isNotEmpty() && stickerTextureId != 0) {
            // --- GIF Animation Logic ---
            val elapsedTime = System.currentTimeMillis() - startTime
            if (elapsedTime > stickerAnimationTime) {
                stickerAnimationTime += stickerFrameDelays[stickerFrameIndex]
                stickerFrameIndex = (stickerFrameIndex + 1) % stickerBitmaps.size
                updateStickerTexture(stickerBitmaps[stickerFrameIndex])
            }
            // --- End GIF Animation Logic ---

            // --- Pass Sticker Size to Shader ---
            val stickerBitmap = stickerBitmaps[stickerFrameIndex]
            GLES30.glUniform2f(stickerSizeHandle, stickerBitmap.width.toFloat(), stickerBitmap.height.toFloat())
            // --- End Sticker Size Logic ---

            GLES30.glActiveTexture(GLES30.GL_TEXTURE1)
            GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, stickerTextureId)
            GLES30.glUniform1i(stickerTextureHandle, 1)
            
            Log.v(TAG, "贴纸纹理绑定成功 - 纹理ID: $stickerTextureId, 尺寸: ${stickerBitmap.width}x${stickerBitmap.height}")
        } else {
            // 当贴纸未启用时，传递默认尺寸和绑定空纹理
            GLES30.glUniform2f(stickerSizeHandle, 1.0f, 1.0f)
            GLES30.glActiveTexture(GLES30.GL_TEXTURE1)
            GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, 0) // 绑定空纹理
            GLES30.glUniform1i(stickerTextureHandle, 1)
        }

        GLES30.glUniformMatrix4fv(effectMvpMatrixHandle, 1, false, effectMvpMatrix, 0)

        // Bind input texture (from previous FBO)
        GLES30.glActiveTexture(GLES30.GL_TEXTURE0)
        GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, inputTexture)
        GLES30.glUniform1i(effectSourceTextureHandle, 0)

        if (borderEnabled && borderTextureId != 0) {
            GLES30.glActiveTexture(GLES30.GL_TEXTURE2)
            GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, borderTextureId)
            GLES30.glUniform1i(borderTextureHandle, 2)
            Log.v(TAG, "边框纹理绑定成功 - 纹理ID: $borderTextureId")
        } else {
            // 当边框未启用时，绑定空纹理
            GLES30.glActiveTexture(GLES30.GL_TEXTURE2)
            GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, 0)
            GLES30.glUniform1i(borderTextureHandle, 2)
        }
        
        // 绑定水印纹理
        if (watermarkEnabled && watermarkTextureId != 0) {
            GLES30.glActiveTexture(GLES30.GL_TEXTURE5)
            GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, watermarkTextureId)
            GLES30.glUniform1i(watermarkTextureHandle, 5)
            Log.v(TAG, "水印纹理绑定成功 - 纹理ID: $watermarkTextureId")
        } else {
            // 当水印未启用时，绑定空纹理
            GLES30.glActiveTexture(GLES30.GL_TEXTURE5)
            GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, 0)
            GLES30.glUniform1i(watermarkTextureHandle, 5)
        }
        
        // **FIX**: Set uniforms based on whether effects are enabled
        val time = (System.currentTimeMillis() - startTime) / 1000.0f
        GLES30.glUniform1f(timeHandle, time)
        GLES30.glUniform2f(resolutionHandle, viewportWidth.toFloat(), viewportHeight.toFloat())

        val finalStickerAlpha = if (stickerEnabled) 1.0f else 0.0f
        GLES30.glUniform1f(stickerAlphaHandle, finalStickerAlpha)

        val finalBorderAlpha = if (borderEnabled) 1.0f else 0.0f
        GLES30.glUniform1f(borderAlphaHandle, finalBorderAlpha)
        
        val finalWatermarkAlpha = if (watermarkEnabled) 0.2f else 0.0f  // 设置水印透明度为0.3
        GLES30.glUniform1f(watermarkAlphaHandle, finalWatermarkAlpha)
        
        // 传递当前帧索引和目标帧索引到着色器
        GLES30.glUniform1i(currentFrameIndexHandle, currentFrameIndex)
        GLES30.glUniform1i(watermarkFrameIndexHandle, watermarkFrameIndex)

        val finalSweepIntensity = if (sweepLightEnabled) sweepLightIntensity else 0.0f
        GLES30.glUniform1f(sweepLightIntensityHandle, finalSweepIntensity)
        
        // 设置扫光的其他参数
        val finalSweepWidth = if (sweepLightEnabled) sweepLightWidth else 0.0f
        val finalSweepAlpha = if (sweepLightEnabled) sweepLightAlpha else 0.0f
        GLES30.glUniform1f(sweepLightWidthHandle, finalSweepWidth)
        GLES30.glUniform1f(sweepLightAlphaHandle, finalSweepAlpha)
        GLES30.glUniform2fv(sweepLightDirectionHandle, 1, sweepLightDirection, 0)

        // Set LUT uniforms with error checking
        val lutActuallyEnabled = lutEnabled && lutTextureId != 0
        GLES30.glUniform1i(lutEnabledHandle, if (lutActuallyEnabled) 1 else 0)
        GLES30.glUniform1f(lutIntensityHandle, if (lutActuallyEnabled) lutIntensity else 0.0f)

        // Always set the LUT texture unit to avoid sampler type conflicts
        GLES30.glActiveTexture(GLES30.GL_TEXTURE3)
        if (lutActuallyEnabled) {
            GLES30.glBindTexture(GLES30.GL_TEXTURE_3D, lutTextureId)
            // 验证纹理绑定是否成功
            val error = GLES30.glGetError()
            if (error != GLES30.GL_NO_ERROR) {
                Log.e(TAG, "LUT纹理绑定失败, error: $error")
                GLES30.glBindTexture(GLES30.GL_TEXTURE_3D, 0)
                GLES30.glUniform1i(lutEnabledHandle, 0) // 禁用LUT避免渲染错误
            }
        } else {
            // Bind a null texture when LUT is disabled
            GLES30.glBindTexture(GLES30.GL_TEXTURE_3D, 0)
        }
        GLES30.glUniform1i(lutTextureHandle, 3)

        // 设置字幕相关的uniform (在其他纹理绑定之后)
        renderSubtitle()

        // 调试信息：输出效果状态
        Log.v(TAG, "特效状态 - 贴纸: $stickerEnabled (alpha=$finalStickerAlpha), 边框: $borderEnabled (alpha=$finalBorderAlpha), 水印: $watermarkEnabled (alpha=$finalWatermarkAlpha)")
        Log.v(TAG, "扫光状态 - 启用: $sweepLightEnabled, 强度: $finalSweepIntensity, 宽度: $finalSweepWidth, 透明度: $finalSweepAlpha, 方向: (${sweepLightDirection[0]}, ${sweepLightDirection[1]})")
        Log.v(TAG, "LUT状态 - 启用: $lutEnabled, 强度: $lutIntensity, 纹理ID: $lutTextureId")
        Log.v(TAG, "纹理ID - 贴纸: $stickerTextureId, 边框: $borderTextureId, 水印: $watermarkTextureId")

        // Enable blending
        GLES30.glEnable(GLES30.GL_BLEND)
        GLES30.glBlendFunc(GLES30.GL_SRC_ALPHA, GLES30.GL_ONE_MINUS_SRC_ALPHA)

        // **FIX**: Use hardcoded attribute locations
        GLES30.glBindBuffer(GLES30.GL_ARRAY_BUFFER, vertexVboId)
        GLES30.glEnableVertexAttribArray(0)
        GLES30.glVertexAttribPointer(0, 2, GLES30.GL_FLOAT, false, 0, 0)

        GLES30.glBindBuffer(GLES30.GL_ARRAY_BUFFER, textureVboId)
        GLES30.glEnableVertexAttribArray(1)
        GLES30.glVertexAttribPointer(1, 2, GLES30.GL_FLOAT, false, 0, 0)

        // Draw
        GLES30.glDrawArrays(GLES30.GL_TRIANGLE_STRIP, 0, 4)
        checkGLError("glDrawArrays in drawEffects")
        
        // **FIX**: Unbind VAO and disable blend after drawing
        GLES30.glDisable(GLES30.GL_BLEND)
        GLES30.glBindVertexArray(0)
        GLES30.glUseProgram(0) // Detach shader program
    }

    private fun drawPipFrame(backgroundTextureId: Int, foregroundTextureId: Int) {
        GLES30.glUseProgram(pipProgramHandle)
        Log.d(TAG, "drawPipFrame using program: $pipProgramHandle")
        
        // 获取矩阵的 uniform 位置
        val stMatrixHandle = GLES30.glGetUniformLocation(pipProgramHandle, "uSTMatrix")
        val mvpMatrixHandle = GLES30.glGetUniformLocation(pipProgramHandle, "uMVPMatrix")
        
        // 设置矩阵 uniforms
        GLES30.glUniformMatrix4fv(stMatrixHandle, 1, false, stMatrix, 0)
        GLES30.glUniformMatrix4fv(mvpMatrixHandle, 1, false, mvpMatrix, 0)
        
        // 设置画中画参数 uniforms
        GLES30.glUniform1f(pipAlphaHandle, pipAlpha)
        GLES30.glUniform4fv(pipRectHandle, 1, pipRect, 0)
        
        // 绑定纹理
        GLES30.glActiveTexture(GLES30.GL_TEXTURE0)
        GLES30.glBindTexture(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, backgroundTextureId)
        GLES30.glUniform1i(backgroundTextureHandle, 0)
        
        GLES30.glActiveTexture(GLES30.GL_TEXTURE1)
        GLES30.glBindTexture(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, foregroundTextureId)
        GLES30.glUniform1i(foregroundTextureHandle, 1)
        
        // 使用 VAO（已在 initGL 中配置好顶点属性）
        GLES30.glBindVertexArray(vaoPip)
        
        // 绘制
        GLES30.glDrawArrays(GLES30.GL_TRIANGLE_STRIP, 0, 4)
        checkGLError("glDrawArrays in drawPipFrame")
        
        // 清理
        GLES30.glBindVertexArray(0)
        GLES30.glUseProgram(0)
    }
    
    private fun updateStickerFrame() {
        val currentTime = System.currentTimeMillis()
        if (currentTime - stickerFrameTime > stickerFrameDuration) {
            stickerFrameTime = currentTime
            currentStickerFrame = (currentStickerFrame + 1) % stickerBitmaps.size
            
            // 更新贴纸纹理
            val bitmap = stickerBitmaps[currentStickerFrame]
            GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, stickerTextureId)
            GLUtils.texImage2D(GLES30.GL_TEXTURE_2D, 0, bitmap, 0)
        }
    }
    
    private fun updateBorderTexture(bitmap: Bitmap) {
        if (borderTextureId == 0) {
            Log.w(TAG, "边框纹理ID无效，跳过更新")
            return
        }
        
        GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, borderTextureId)
        GLUtils.texImage2D(GLES30.GL_TEXTURE_2D, 0, bitmap, 0)
        GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_MIN_FILTER, GLES30.GL_LINEAR)
        GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_MAG_FILTER, GLES30.GL_LINEAR)
        GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_WRAP_S, GLES30.GL_CLAMP_TO_EDGE)
        GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_WRAP_T, GLES30.GL_CLAMP_TO_EDGE)
        GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, 0)
        
        checkGLError("updateBorderTexture")
    }
    
    private fun updateWatermarkTexture(bitmap: Bitmap) {
        if (watermarkTextureId == 0) {
            Log.w(TAG, "水印纹理ID无效，跳过更新")
            return
        }
        
        GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, watermarkTextureId)
        GLUtils.texImage2D(GLES30.GL_TEXTURE_2D, 0, bitmap, 0)
        GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_MIN_FILTER, GLES30.GL_LINEAR)
        GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_MAG_FILTER, GLES30.GL_LINEAR)
        GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_WRAP_S, GLES30.GL_CLAMP_TO_EDGE)
        GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_WRAP_T, GLES30.GL_CLAMP_TO_EDGE)
        GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, 0)
        
        checkGLError("updateWatermarkTexture")
    }
    
    override fun release() {
        super.release()
        
        // 释放程序
        if (pipProgramHandle != 0) {
            GLES30.glDeleteProgram(pipProgramHandle)
            pipProgramHandle = 0
        }
        
        if (effectProgramHandle != 0) {
            GLES30.glDeleteProgram(effectProgramHandle)
            effectProgramHandle = 0
        }
        
        // 释放纹理
        val textures = mutableListOf(pipTextureId, stickerTextureId, borderTextureId, watermarkTextureId, fboTextureIdA, fboTextureIdB, lutTextureId)
        textures.removeAll { it == 0 }
        
        if (textures.isNotEmpty()) {
            GLES30.glDeleteTextures(textures.size, textures.toIntArray(), 0)
        }
        
        // 释放 FBO
        val fbos = mutableListOf(fboIdA, fboIdB)
        fbos.removeAll { it == 0 }
        if (fbos.isNotEmpty()) {
            GLES30.glDeleteFramebuffers(fbos.size, fbos.toIntArray(), 0)
        }
        
        // 释放 VAO
        val vaos = intArrayOf(vaoPip, vaoEffect)
        GLES30.glDeleteVertexArrays(2, vaos, 0)

        // 释放位图
        stickerBitmaps.forEach { it.recycle() }
        stickerBitmaps.clear()
        borderBitmap?.recycle()
        borderBitmap = null
        watermarkBitmap?.recycle()
        watermarkBitmap = null
        subtitleBitmap?.recycle()
        subtitleBitmap = null
    }
    
    /**
     * 渲染字幕到纹理
     */
    private fun renderSubtitle() {
        if (!subtitleEnabled || subtitleData == null) {
            // 字幕未启用，设置透明度为0并绑定空纹理
            GLES30.glUniform1f(subtitleAlphaHandle, 0.0f)
            GLES30.glActiveTexture(GLES30.GL_TEXTURE4)
            GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, 0)
            GLES30.glUniform1i(subtitleTextureHandle, 4)
            return
        }
        
        val currentSubtitle = getCurrentSubtitle(currentVideoTimeMs)
        
        if (currentSubtitle == null) {
            // 当前时间没有字幕，设置透明度为0并绑定空纹理
            GLES30.glUniform1f(subtitleAlphaHandle, 0.0f)
            GLES30.glActiveTexture(GLES30.GL_TEXTURE4)
            GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, 0)
            GLES30.glUniform1i(subtitleTextureHandle, 4)
            return
        }
        
        // 检查是否需要更新字幕纹理
        if (needsSubtitleUpdate(currentSubtitle)) {
            updateSubtitleTexture(currentSubtitle)
        }
        
        // 设置字幕uniform
        if (subtitleTextureId != 0) {
            GLES30.glActiveTexture(GLES30.GL_TEXTURE4)
            GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, subtitleTextureId)
            GLES30.glUniform1i(subtitleTextureHandle, 4)
            
            // 固定字幕显示区域，最多支持三行文字
            val lines = currentSubtitle.text.split("\n")
            
            // 固定显示区域参数（支持最多三行文字）
            val fixedWidth = 0.8f // 宽度占视频的80%
            val fixedHeight = 0.25f // 高度占视频的25%（支持三行文字）
            val centerX = 0.1f // 水平居中：(1.0 - 0.8) / 2 = 0.1
            val bottomY = 0.05f // 距离底部5%的位置
            
            // 设置固定的字幕显示区域
            val subtitleRect = floatArrayOf(centerX, bottomY, fixedWidth, fixedHeight)
            GLES30.glUniform4fv(subtitleRectHandle, 1, subtitleRect, 0)
            
//            Log.d(TAG, "固定显示区域: 行数=${lines.size}, 宽度=${fixedWidth}(${fixedWidth*100}%), 高度=${fixedHeight}(${fixedHeight*100}%)")
//            Log.d(TAG, "字幕位置: X=${centerX}(居中), Y=${bottomY}(底部)")
            
            // 设置字幕透明度
            GLES30.glUniform1f(subtitleAlphaHandle, 1.0f)
            
//            Log.d(TAG, "字幕区域详情 - x: ${subtitleRect[0]}, y: ${subtitleRect[1]}, width: ${subtitleRect[2]}, height: ${subtitleRect[3]}")
//            Log.d(TAG, "当前视频时间: ${currentVideoTimeMs}ms, 字幕时间: ${currentSubtitle.getStartTimeMs()}-${currentSubtitle.getEndTimeMs()}ms")
        } else {
            // 纹理创建失败，设置透明度为0并绑定空纹理
            GLES30.glUniform1f(subtitleAlphaHandle, 0.0f)
            GLES30.glActiveTexture(GLES30.GL_TEXTURE4)
            GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, 0)
            GLES30.glUniform1i(subtitleTextureHandle, 4)
        }
    }
    
    /**
     * 根据当前时间获取应该显示的字幕
     */
    private fun getCurrentSubtitle(currentVideoTimeMs: Long): SubtitleItem? {
        val subtitles = subtitleData?.subtitles ?: return null
        
        return subtitles.find { subtitle ->
            val startTime = subtitle.getStartTimeMs()
            val endTime = subtitle.getEndTimeMs()
            currentVideoTimeMs >= startTime && currentVideoTimeMs <= endTime
        }
    }
    
    /**
     * 检查是否需要更新字幕纹理
     */
    private var lastSubtitleText: String? = null
    private fun needsSubtitleUpdate(subtitle: SubtitleItem): Boolean {
        return lastSubtitleText != subtitle.text
    }
    
    /**
     * 更新字幕纹理
     */
    private fun updateSubtitleTexture(subtitle: SubtitleItem) {
        try {
            // 创建字幕位图
            val textBitmap = createSubtitleBitmap(subtitle)
            
            if (textBitmap != null) {
                // 如果已有纹理，先删除
                if (subtitleTextureId != 0) {
                    GLES30.glDeleteTextures(1, intArrayOf(subtitleTextureId), 0)
                }
                
                // 创建新纹理
                val textures = IntArray(1)
                GLES30.glGenTextures(1, textures, 0)
                subtitleTextureId = textures[0]
                
                GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, subtitleTextureId)
                GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_MIN_FILTER, GLES30.GL_LINEAR)
                GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_MAG_FILTER, GLES30.GL_LINEAR)
                GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_WRAP_S, GLES30.GL_CLAMP_TO_EDGE)
                GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_WRAP_T, GLES30.GL_CLAMP_TO_EDGE)
                
                GLUtils.texImage2D(GLES30.GL_TEXTURE_2D, 0, textBitmap, 0)
                
                // 回收旧位图
                subtitleBitmap?.recycle()
                subtitleBitmap = textBitmap
                
                lastSubtitleText = subtitle.text
                
                Log.d(TAG, "字幕纹理更新成功 - ID: $subtitleTextureId, 尺寸: ${textBitmap.width}x${textBitmap.height}")
            }
        } catch (e: Exception) {
            Log.e(TAG, "更新字幕纹理失败", e)
        }
    }
    
    /**
     * 创建字幕位图
     */
    private fun createSubtitleBitmap(subtitle: SubtitleItem): Bitmap? {
        try {
            val fontData = subtitleData?.fontDefault
            val text = subtitle.text
            
            // 创建画布和Paint
            val paint = android.graphics.Paint().apply {
                textSize = 72f // 调整字体大小
                isAntiAlias = true
                textAlign = android.graphics.Paint.Align.CENTER
                
                // 尝试加载本地字体文件
                fontData?.localFont?.let { fontPath ->
                    try {
                        if (fontPath.isNotEmpty() && java.io.File(fontPath).exists()) {
                            typeface = android.graphics.Typeface.createFromFile(fontPath)
                            Log.d(TAG, "成功加载本地字体: $fontPath")
                        } else {
                            Log.w(TAG, "本地字体文件不存在或路径为空: $fontPath")
                        }
                    } catch (e: Exception) {
                        Log.e(TAG, "加载本地字体失败: $fontPath", e)
                        // 使用默认字体
                        typeface = android.graphics.Typeface.DEFAULT_BOLD
                    }
                } ?: run {
                    // 如果没有本地字体，使用粗体默认字体
                    typeface = android.graphics.Typeface.DEFAULT_BOLD
                }
            }
            
            // 计算多行文本尺寸（这里只是为了兼容原有逻辑，实际不再使用maxWidth来决定位图大小）
            val lines = text.split("\n")
            val bounds = android.graphics.Rect()
            var maxWidth = 0
            
            // 找出最宽的行（保留原有逻辑）
            lines.forEach { line ->
                paint.getTextBounds(line, 0, line.length, bounds)
                maxWidth = maxOf(maxWidth, bounds.width())
            }
            
            val lineHeight = paint.fontMetrics.let { it.bottom - it.top }
            
            // 创建固定尺寸的位图，适合显示区域
            val outlineWidth = 8

            // 固定位图尺寸，基于视频尺寸和显示区域比例
            val videoWidth = viewportWidth.toFloat()
            val videoHeight = viewportHeight.toFloat()
            val bitmapWidth = (videoWidth * 0.8f).toInt() + outlineWidth // 对应80%宽度的显示区域
            val bitmapHeight = (videoHeight * 0.3f).toInt() + outlineWidth // 对应30%高度的显示区域
            
            Log.d(TAG, "固定位图尺寸: ${bitmapWidth}x${bitmapHeight}, 视频尺寸: ${videoWidth.toInt()}x${videoHeight.toInt()}")
            
            if (bitmapWidth <= 0 || bitmapHeight <= 0) {
                Log.w(TAG, "字幕尺寸无效: ${bitmapWidth}x${bitmapHeight}")
                return null
            }
            
            // 创建固定尺寸的位图
            val bitmap = createBitmap(bitmapWidth, bitmapHeight)
            val canvas = android.graphics.Canvas(bitmap)
            
            // 清空背景为透明
            canvas.drawColor(android.graphics.Color.TRANSPARENT)
            
            // 计算文本在位图中的居中位置
            val totalTextHeight = lineHeight * lines.size
            val startY = bitmapHeight / 2f - totalTextHeight / 2f + lineHeight
            
            // 先绘制所有行的描边
            fontData?.outline1?.let { outline ->
                if (outline.width > 0) {
                    paint.strokeJoin = android.graphics.Paint.Join.ROUND
                    paint.strokeCap = android.graphics.Paint.Cap.ROUND
                    paint.style = android.graphics.Paint.Style.STROKE
                    
                    paint.strokeWidth = outlineWidth.toFloat()
                    paint.color = outline.color.toColorInt()
                    lines.forEachIndexed { index, line ->
                        val y = startY + index * lineHeight
                        canvas.drawText(line, bitmapWidth / 2f, y, paint) // 在固定位图中水平居中
                    }
                }
            }
            
            // 最后绘制所有行的填充文字
            paint.style = android.graphics.Paint.Style.FILL
            paint.strokeWidth = 0f
            val textColor = fontData?.color ?: "#FFFFFF"
            paint.color = textColor.toColorInt()
            
            lines.forEachIndexed { index, line ->
                val y = startY + index * lineHeight
                canvas.drawText(line, bitmapWidth / 2f, y, paint) // 在固定位图中水平居中
            }
            
            Log.d(TAG, "绘制字幕填充文字: 原始颜色=${textColor}, 最终颜色=${String.format("#%06X", paint.color and 0xFFFFFF)}, 行数=${lines.size}")
            Log.d(TAG, "字幕位图创建完成: 固定尺寸=${bitmapWidth}x${bitmapHeight}, 字体=${fontData?.type ?: "默认"}(42px), 文本在位图中居中")
            
            return bitmap
            
        } catch (e: Exception) {
            Log.e(TAG, "创建字幕位图失败", e)
            return null
        }
    }
} 