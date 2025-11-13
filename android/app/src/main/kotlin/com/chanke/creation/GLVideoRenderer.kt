package com.chanke.creation

import android.graphics.SurfaceTexture
import android.opengl.*
import android.util.Log
import android.view.Surface
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.FloatBuffer
import java.util.Arrays

/**
 * OpenGL ES 视频渲染器基类
 * 提供基础的 OpenGL 渲染功能和纹理管理
 */
open class GLVideoRenderer {

    companion object {
        private const val TAG = "GLVideoRenderer"
        
        // 顶点坐标（屏幕坐标）
        private val VERTEX_COORDINATES = floatArrayOf(
            -1.0f, -1.0f,  // 左下
             1.0f, -1.0f,  // 右下
            -1.0f,  1.0f,  // 左上
             1.0f,  1.0f   // 右上
        )
        
        // 纹理坐标
        private val TEXTURE_COORDINATES = floatArrayOf(
            0.0f, 0.0f,    // 左下
            1.0f, 0.0f,    // 右下
            0.0f, 1.0f,    // 左上
            1.0f, 1.0f     // 右上
        )
        
        // 基础顶点着色器
        const val VERTEX_SHADER = """#version 300 es
            layout(location = 0) in vec4 aPosition;
            layout(location = 1) in vec2 aTextureCoord;
            out vec2 vTextureCoord;
            uniform mat4 uMVPMatrix;
            uniform mat4 uSTMatrix;
            
            void main() {
                gl_Position = uMVPMatrix * aPosition;
                // Apply the transform matrix to the texture coordinate
                vTextureCoord = (uSTMatrix * vec4(aTextureCoord, 0.0, 1.0)).xy;
            }
        """
        
        // 基础片段着色器（外部纹理）
        private const val FRAGMENT_SHADER_OES = """#version 300 es
            #extension GL_OES_EGL_image_external_essl3 : require
            precision mediump float;
            in vec2 vTextureCoord;
            out vec4 fragColor;
            uniform samplerExternalOES sTexture;
            
            void main() {
                fragColor = texture(sTexture, vTextureCoord);
            }
        """
        
        // 基础片段着色器（2D纹理）
        private const val FRAGMENT_SHADER_2D = """#version 300 es
            precision mediump float;
            in vec2 vTextureCoord;
            out vec4 fragColor;
            uniform sampler2D sTexture;
            
            void main() {
                fragColor = texture(sTexture, vTextureCoord);
            }
        """
    }
    
    // OpenGL 相关变量
    protected var programHandle = 0
    protected var vertexShaderHandle = 0
    protected var fragmentShaderHandle = 0

    protected var programHandle2D = 0
    protected var vertexShaderHandle2D = 0
    protected var fragmentShaderHandle2D = 0
    
    // 属性位置
    protected var positionHandle = 0
    protected var textureCoordHandle = 0
    protected var mvpMatrixHandle = 0
    protected var stMatrixHandle = 0
    protected var textureHandle = 0

    protected var positionHandle2D = 0
    protected var textureCoordHandle2D = 0
    protected var mvpMatrixHandle2D = 0
    protected var stMatrixHandle2D = 0
    protected var textureHandle2D = 0
    
    // VBO (Vertex Buffer Object) 句柄
    protected var vertexVboId = 0
    protected var textureVboId = 0

    // VBO and VAO handles
    protected var vaoOES = 0
    protected var vao2D = 0

    // 矩阵
    val mvpMatrix = FloatArray(16)
    val stMatrix = FloatArray(16)
    
    // 纹理 ID
    protected var textureId = 0
    
    // EGL 相关
    protected var eglDisplay: EGLDisplay? = null
    protected var eglContext: EGLContext? = null
    protected var eglSurface: EGLSurface? = null
    
    // 渲染尺寸
    var viewportWidth = 0
    var viewportHeight = 0
    
    init {
        // 初始化顶点缓冲区
        // vertexBuffer = ByteBuffer.allocateDirect(VERTEX_COORDINATES.size * 4)
        //     .order(ByteOrder.nativeOrder())
        //     .asFloatBuffer()
        //     .put(VERTEX_COORDINATES)
        //     .apply { position(0) }
            
        // 初始化纹理缓冲区
        // textureBuffer = ByteBuffer.allocateDirect(TEXTURE_COORDINATES.size * 4)
        //     .order(ByteOrder.nativeOrder())
        //     .asFloatBuffer()
        //     .put(TEXTURE_COORDINATES)
        //     .apply { position(0) }
            
        // 初始化矩阵
        Matrix.setIdentityM(mvpMatrix, 0)
        Matrix.setIdentityM(stMatrix, 0)
    }
    
    /**
     * 初始化 EGL 环境
     */
    fun initEGL(surface: Surface? = null, sharedContext: EGLContext? = null) {
        eglDisplay = EGL14.eglGetDisplay(EGL14.EGL_DEFAULT_DISPLAY)
        if (eglDisplay == EGL14.EGL_NO_DISPLAY) {
            throw RuntimeException("无法获取 EGL display")
        }
        
        val version = IntArray(2)
        if (!EGL14.eglInitialize(eglDisplay, version, 0, version, 1)) {
            throw RuntimeException("无法初始化 EGL")
        }
        
        // 配置属性
        val attribList = intArrayOf(
            EGL14.EGL_RED_SIZE, 8,
            EGL14.EGL_GREEN_SIZE, 8,
            EGL14.EGL_BLUE_SIZE, 8,
            EGL14.EGL_ALPHA_SIZE, 8,
            EGL14.EGL_RENDERABLE_TYPE, EGLExt.EGL_OPENGL_ES3_BIT_KHR,
            EGL14.EGL_NONE
        )
        
        val configs = arrayOfNulls<EGLConfig>(1)
        val numConfigs = IntArray(1)
        if (!EGL14.eglChooseConfig(eglDisplay, attribList, 0, configs, 0, configs.size, numConfigs, 0)) {
            throw RuntimeException("无法选择 EGL 配置")
        }
        
        // 创建上下文
        val contextAttribs = intArrayOf(
            EGL14.EGL_CONTEXT_CLIENT_VERSION, 3,
            EGL14.EGL_NONE
        )
        
        eglContext = EGL14.eglCreateContext(
            eglDisplay,
            configs[0],
            sharedContext ?: EGL14.EGL_NO_CONTEXT,
            contextAttribs,
            0
        )
        
        if (eglContext == EGL14.EGL_NO_CONTEXT) {
            throw RuntimeException("无法创建 EGL 上下文")
        }
        
        // 创建 Surface
        if (surface != null) {
            val surfaceAttribs = intArrayOf(EGL14.EGL_NONE)
            eglSurface = EGL14.eglCreateWindowSurface(eglDisplay, configs[0], surface, surfaceAttribs, 0)
            
            if (eglSurface == EGL14.EGL_NO_SURFACE) {
                throw RuntimeException("无法创建 EGL surface")
            }
        }
    }
    
    /**
     * 设置当前 EGL 上下文
     */
    fun makeCurrent() {
        if (!EGL14.eglMakeCurrent(eglDisplay, eglSurface, eglSurface, eglContext)) {
            throw RuntimeException("eglMakeCurrent 失败")
        }
    }
    
    /**
     * 交换缓冲区
     */
    fun swapBuffers(): Boolean {
        return EGL14.eglSwapBuffers(eglDisplay, eglSurface)
    }

    /**
     * 设置当前帧的显示时间戳
     * @param nanos 时间戳，单位纳秒
     */
    fun setPresentationTime(nanos: Long) {
        if (eglSurface != null) {
            EGLExt.eglPresentationTimeANDROID(eglDisplay, eglSurface, nanos)
        }
    }
    
    /**
     * 初始化 OpenGL 程序
     */
    open fun initGL() {
        // 创建和编译着色器
        vertexShaderHandle = loadShader(GLES30.GL_VERTEX_SHADER, VERTEX_SHADER)
        fragmentShaderHandle = loadShader(GLES30.GL_FRAGMENT_SHADER, getFragmentShader())
        
        // 创建程序
        programHandle = GLES30.glCreateProgram()
        if (programHandle == 0) {
            throw RuntimeException("无法创建 OpenGL 程序")
        }
        
        // 附加着色器
        GLES30.glAttachShader(programHandle, vertexShaderHandle)
        GLES30.glAttachShader(programHandle, fragmentShaderHandle)
        
        // 链接程序
        GLES30.glLinkProgram(programHandle)
        
        val linkStatus = IntArray(1)
        GLES30.glGetProgramiv(programHandle, GLES30.GL_LINK_STATUS, linkStatus, 0)
        if (linkStatus[0] != GLES30.GL_TRUE) {
            val error = GLES30.glGetProgramInfoLog(programHandle)
            GLES30.glDeleteProgram(programHandle)
            throw RuntimeException("无法链接程序: $error")
        }
        
        // 获取属性位置
        positionHandle = GLES30.glGetAttribLocation(programHandle, "aPosition")
        textureCoordHandle = GLES30.glGetAttribLocation(programHandle, "aTextureCoord")
        mvpMatrixHandle = GLES30.glGetUniformLocation(programHandle, "uMVPMatrix")
        stMatrixHandle = GLES30.glGetUniformLocation(programHandle, "uSTMatrix")
        textureHandle = GLES30.glGetUniformLocation(programHandle, "sTexture")
        
        // 创建和初始化 2D 纹理程序
        vertexShaderHandle2D = loadShader(GLES30.GL_VERTEX_SHADER, VERTEX_SHADER)
        fragmentShaderHandle2D = loadShader(GLES30.GL_FRAGMENT_SHADER, FRAGMENT_SHADER_2D)
        
        programHandle2D = GLES30.glCreateProgram()
        if (programHandle2D == 0) {
            throw RuntimeException("无法创建 2D OpenGL 程序")
        }
        
        GLES30.glAttachShader(programHandle2D, vertexShaderHandle2D)
        GLES30.glAttachShader(programHandle2D, fragmentShaderHandle2D)
        GLES30.glLinkProgram(programHandle2D)
        
        val linkStatus2D = IntArray(1)
        GLES30.glGetProgramiv(programHandle2D, GLES30.GL_LINK_STATUS, linkStatus2D, 0)
        if (linkStatus2D[0] != GLES30.GL_TRUE) {
            val error = GLES30.glGetProgramInfoLog(programHandle2D)
            GLES30.glDeleteProgram(programHandle2D)
            throw RuntimeException("无法链接 2D 程序: $error")
        }
        
        // 获取 2D 程序的属性位置
        positionHandle2D = GLES30.glGetAttribLocation(programHandle2D, "aPosition")
        textureCoordHandle2D = GLES30.glGetAttribLocation(programHandle2D, "aTextureCoord")
        mvpMatrixHandle2D = GLES30.glGetUniformLocation(programHandle2D, "uMVPMatrix")
        stMatrixHandle2D = GLES30.glGetUniformLocation(programHandle2D, "uSTMatrix")
        textureHandle2D = GLES30.glGetUniformLocation(programHandle2D, "sTexture")
        
        // 验证程序
        GLES30.glValidateProgram(programHandle)
        val validateStatus = IntArray(1)
        GLES30.glGetProgramiv(programHandle, GLES30.GL_VALIDATE_STATUS, validateStatus, 0)
        if (validateStatus[0] != GLES30.GL_TRUE) {
            Log.e(TAG, "Error validating program: " + GLES30.glGetProgramInfoLog(programHandle))
        }
        
        GLES30.glValidateProgram(programHandle2D)
        val validateStatus2D = IntArray(1)
        GLES30.glGetProgramiv(programHandle2D, GLES30.GL_VALIDATE_STATUS, validateStatus2D, 0)
        if (validateStatus2D[0] != GLES30.GL_TRUE) {
            Log.e(TAG, "Error validating program 2D: " + GLES30.glGetProgramInfoLog(programHandle2D))
        }

        // 创建并填充 VBO
        val vbos = IntArray(2)
        GLES30.glGenBuffers(2, vbos, 0)
        vertexVboId = vbos[0]
        textureVboId = vbos[1]

        val vertexBuffer = ByteBuffer.allocateDirect(VERTEX_COORDINATES.size * 4)
            .order(ByteOrder.nativeOrder()).asFloatBuffer().put(VERTEX_COORDINATES).apply { position(0) }
        GLES30.glBindBuffer(GLES30.GL_ARRAY_BUFFER, vertexVboId)
        GLES30.glBufferData(GLES30.GL_ARRAY_BUFFER, vertexBuffer.capacity() * 4, vertexBuffer, GLES30.GL_STATIC_DRAW)

        val textureBuffer = ByteBuffer.allocateDirect(TEXTURE_COORDINATES.size * 4)
            .order(ByteOrder.nativeOrder()).asFloatBuffer().put(TEXTURE_COORDINATES).apply { position(0) }
        GLES30.glBindBuffer(GLES30.GL_ARRAY_BUFFER, textureVboId)
        GLES30.glBufferData(GLES30.GL_ARRAY_BUFFER, textureBuffer.capacity() * 4, textureBuffer, GLES30.GL_STATIC_DRAW)

        GLES30.glBindBuffer(GLES30.GL_ARRAY_BUFFER, 0)

        // **FIX**: Bind attribute locations before linking
        GLES30.glBindAttribLocation(programHandle, 0, "aPosition")
        GLES30.glBindAttribLocation(programHandle, 1, "aTextureCoord")
        GLES30.glLinkProgram(programHandle)
        
        // Get uniform locations
        mvpMatrixHandle = GLES30.glGetUniformLocation(programHandle, "uMVPMatrix")
        stMatrixHandle = GLES30.glGetUniformLocation(programHandle, "uSTMatrix")
        textureHandle = GLES30.glGetUniformLocation(programHandle, "sTexture")

        // **FIX**: Bind attribute locations for 2D program before linking
        GLES30.glBindAttribLocation(programHandle2D, 0, "aPosition")
        GLES30.glBindAttribLocation(programHandle2D, 1, "aTextureCoord")
        GLES30.glLinkProgram(programHandle2D)
        
        // Get 2D uniform locations
        mvpMatrixHandle2D = GLES30.glGetUniformLocation(programHandle2D, "uMVPMatrix")
        stMatrixHandle2D = GLES30.glGetUniformLocation(programHandle2D, "uSTMatrix")
        textureHandle2D = GLES30.glGetUniformLocation(programHandle2D, "sTexture")

        // Create and configure VAOs
        val vaos = IntArray(2)
        GLES30.glGenVertexArrays(2, vaos, 0)
        vaoOES = vaos[0]
        vao2D = vaos[1]

        // Configure vaoOES for programHandle
        GLES30.glBindVertexArray(vaoOES)
        GLES30.glBindBuffer(GLES30.GL_ARRAY_BUFFER, vertexVboId)
        GLES30.glEnableVertexAttribArray(0)
        GLES30.glVertexAttribPointer(0, 2, GLES30.GL_FLOAT, false, 0, 0)
        GLES30.glBindBuffer(GLES30.GL_ARRAY_BUFFER, textureVboId)
        GLES30.glEnableVertexAttribArray(1)
        GLES30.glVertexAttribPointer(1, 2, GLES30.GL_FLOAT, false, 0, 0)
        GLES30.glBindVertexArray(0)
        
        // Configure vao2D for programHandle2D
        GLES30.glBindVertexArray(vao2D)
        GLES30.glBindBuffer(GLES30.GL_ARRAY_BUFFER, vertexVboId)
        GLES30.glEnableVertexAttribArray(0)
        GLES30.glVertexAttribPointer(0, 2, GLES30.GL_FLOAT, false, 0, 0)
        GLES30.glBindBuffer(GLES30.GL_ARRAY_BUFFER, textureVboId)
        GLES30.glEnableVertexAttribArray(1)
        GLES30.glVertexAttribPointer(1, 2, GLES30.GL_FLOAT, false, 0, 0)
        GLES30.glBindVertexArray(0)
        
        GLES30.glBindBuffer(GLES30.GL_ARRAY_BUFFER, 0)
    }
    
    /**
     * 获取片段着色器（子类可重写）
     */
    protected open fun getFragmentShader(): String {
        return FRAGMENT_SHADER_OES
    }
    
    /**
     * 加载着色器
     */
    protected fun loadShader(type: Int, source: String): Int {
        val shader = GLES30.glCreateShader(type)
        if (shader == 0) {
            throw RuntimeException("无法创建着色器")
        }
        
        GLES30.glShaderSource(shader, source)
        GLES30.glCompileShader(shader)
        
        val compiled = IntArray(1)
        GLES30.glGetShaderiv(shader, GLES30.GL_COMPILE_STATUS, compiled, 0)
        if (compiled[0] == 0) {
            val error = GLES30.glGetShaderInfoLog(shader)
            GLES30.glDeleteShader(shader)
            throw RuntimeException("无法编译着色器: $error")
        }
        
        return shader
    }
    
    /**
     * 创建纹理
     */
    protected open fun createTexture() {
        val textures = IntArray(1)
        GLES30.glGenTextures(1, textures, 0)
        textureId = textures[0]
        
        GLES30.glBindTexture(getTextureTarget(), textureId)
        GLES30.glTexParameteri(getTextureTarget(), GLES30.GL_TEXTURE_MIN_FILTER, GLES30.GL_LINEAR)
        GLES30.glTexParameteri(getTextureTarget(), GLES30.GL_TEXTURE_MAG_FILTER, GLES30.GL_LINEAR)
        GLES30.glTexParameteri(getTextureTarget(), GLES30.GL_TEXTURE_WRAP_S, GLES30.GL_CLAMP_TO_EDGE)
        GLES30.glTexParameteri(getTextureTarget(), GLES30.GL_TEXTURE_WRAP_T, GLES30.GL_CLAMP_TO_EDGE)
    }
    
    /**
     * 获取纹理目标类型
     */
    protected open fun getTextureTarget(): Int {
        return GLES11Ext.GL_TEXTURE_EXTERNAL_OES
    }
    
    /**
     * 设置视口大小
     */
    open fun setViewportSize(width: Int, height: Int) {
        if (width <= 0 || height <= 0) {
            Log.e(TAG, "Invalid viewport size: ${width}x${height}")
            return
        }
        
        viewportWidth = width
        viewportHeight = height
        
        Log.d(TAG, "Viewport size set to: ${width}x${height}")
    }
    
    /**
     * 渲染一帧
     * @param textureId 纹理ID
     * @param isExternalTexture 是否是 OES 外部纹理
     */
    open fun drawFrame(
        textureId: Int,
        isExternalTexture: Boolean = true,
        overrideViewportW: Int? = null,
        overrideViewportH: Int? = null
    ) {
//        Log.d(TAG, "drawFrame called with textureId: $textureId, isExternal: $isExternalTexture, override: ${overrideViewportW}x${overrideViewportH}")
        GLES30.glBindVertexArray(0) // Unbind any existing VAO
        
        // **FIX**: The caller is responsible for binding the correct framebuffer (either an FBO or the default '0').
        // This method should not change the framebuffer binding.
        // GLES30.glBindFramebuffer(GLES30.GL_FRAMEBUFFER, 0)

        // 检查当前帧缓冲区状态
        val fbStatus = GLES30.glCheckFramebufferStatus(GLES30.GL_FRAMEBUFFER)
        if (fbStatus != GLES30.GL_FRAMEBUFFER_COMPLETE) {
            Log.e(TAG, "Invalid framebuffer state before drawing: $fbStatus")
            return
        }

        if (textureId == 0) {
            Log.e(TAG, "drawFrame: invalid textureId 0")
            return
        }
        
        // 设置视口和清屏
        val drawW = overrideViewportW ?: viewportWidth
        val drawH = overrideViewportH ?: viewportHeight
        GLES30.glViewport(0, 0, drawW, drawH)
//        Log.d(TAG, "Viewport set to: ${drawW}x${drawH}")
        GLES30.glClearColor(0f, 0f, 0f, 1f)
        GLES30.glClear(GLES30.GL_COLOR_BUFFER_BIT)
        
        checkGLError("drawFrame start")
        
        val currentProgramHandle = if (isExternalTexture) programHandle else programHandle2D
//        Log.d(TAG, "Using program: $currentProgramHandle (OES: $isExternalTexture)")
        val currentVao = if (isExternalTexture) vaoOES else vao2D
        val currentMvpMatrixHandle = if (isExternalTexture) mvpMatrixHandle else mvpMatrixHandle2D
        val currentStMatrixHandle = if (isExternalTexture) stMatrixHandle else stMatrixHandle2D
        val currentTextureHandle = if (isExternalTexture) textureHandle else textureHandle2D

        if (currentProgramHandle == 0) {
            Log.e(TAG, "drawFrame: program handle is 0")
            return
        }

        GLES30.glUseProgram(currentProgramHandle)
        GLES30.glBindVertexArray(currentVao)
        checkGLError("glUseProgram")

        // 激活纹理并绑定
        GLES30.glActiveTexture(GLES30.GL_TEXTURE0)
        val textureTarget = if (isExternalTexture) GLES11Ext.GL_TEXTURE_EXTERNAL_OES else GLES30.GL_TEXTURE_2D
        GLES30.glBindTexture(textureTarget, textureId)
        checkGLError("glBindTexture")

        // Set uniforms
        GLES30.glUniform1i(currentTextureHandle, 0)
        GLES30.glUniformMatrix4fv(currentMvpMatrixHandle, 1, false, mvpMatrix, 0)

        // **FIX**: Apply the correct stMatrix. If it's a standard 2D texture,
        // this should be an identity matrix. If it's an OES texture, it's the
        // transform matrix from the SurfaceTexture.
        GLES30.glUniformMatrix4fv(currentStMatrixHandle, 1, false, stMatrix, 0)
        if (!isExternalTexture) {
            Log.d(TAG, "stMatrix for 2D texture: ${Arrays.toString(stMatrix)}")
        }

        // Draw
        GLES30.glDrawArrays(GLES30.GL_TRIANGLE_STRIP, 0, 4)
        checkGLError("glDrawArrays")

        // Cleanup
        GLES30.glBindVertexArray(0)
        GLES30.glBindTexture(textureTarget, 0)
        GLES30.glUseProgram(0)
    }
    
    /**
     * 释放资源
     */
    open fun release() {
        GLES30.glDeleteProgram(programHandle)
        GLES30.glDeleteProgram(programHandle2D)
        GLES30.glDeleteShader(vertexShaderHandle)
        GLES30.glDeleteShader(fragmentShaderHandle)
        GLES30.glDeleteShader(vertexShaderHandle2D)
        GLES30.glDeleteShader(fragmentShaderHandle2D)
        
        val textures = intArrayOf(textureId)
        GLES30.glDeleteTextures(1, textures, 0)

        val buffers = intArrayOf(vertexVboId, textureVboId)
        GLES30.glDeleteBuffers(2, buffers, 0)
        
        // Delete VAOs
        val vaos = intArrayOf(vaoOES, vao2D)
        GLES30.glDeleteVertexArrays(2, vaos, 0)

        // 释放 EGL 资源
        if (eglDisplay != EGL14.EGL_NO_DISPLAY) {
            EGL14.eglMakeCurrent(eglDisplay, EGL14.EGL_NO_SURFACE, EGL14.EGL_NO_SURFACE, EGL14.EGL_NO_CONTEXT)
            
            if (eglSurface != EGL14.EGL_NO_SURFACE) {
                EGL14.eglDestroySurface(eglDisplay, eglSurface)
                eglSurface = EGL14.EGL_NO_SURFACE
            }
            
            if (eglContext != EGL14.EGL_NO_CONTEXT) {
                EGL14.eglDestroyContext(eglDisplay, eglContext)
                eglContext = EGL14.EGL_NO_CONTEXT
            }
            
            EGL14.eglTerminate(eglDisplay)
            eglDisplay = EGL14.EGL_NO_DISPLAY
        }
    }
    
    /**
     * 检查 OpenGL 错误
     */
    protected fun checkGLError(op: String) {
        val error = GLES30.glGetError()
        if (error != GLES30.GL_NO_ERROR) {
            Log.e(TAG, "$op: glError $error")
            throw RuntimeException("$op: glError $error")
        }
    }
} 