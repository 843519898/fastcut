package com.chanke.creation.bean

import android.util.Log
import org.json.JSONArray
import java.io.File

/**
 * 视频效果参数数据类
 */
data class VideoEffectParam(
    val name: String,
    val icon: String,
    val localUrl: String
) {
    companion object {
        /**
         * 从JSON字符串解析视频效果参数列表
         */
        fun fromJson(jsonString: String): List<VideoEffectParam> {
            return try {
                Log.d("VideoEffectParam", "开始解析JSON, 长度: ${jsonString.length}")
                Log.d("VideoEffectParam", "JSON内容: $jsonString")
                
                val result = mutableListOf<VideoEffectParam>()
                val jsonArray = JSONArray(jsonString)
                
                Log.d("VideoEffectParam", "JSON数组长度: ${jsonArray.length()}")
                
                for (i in 0 until jsonArray.length()) {
                    val jsonObject = jsonArray.getJSONObject(i)
                    val param = VideoEffectParam(
                        name = jsonObject.getString("name"),
                        icon = jsonObject.getString("icon"),
                        localUrl = jsonObject.optString("localUrl", "")
                    )
                    result.add(param)
                    Log.d("VideoEffectParam", "解析第${i+1}个参数: ${param.name}, localUrl: ${param.localUrl}")
                }
                
                Log.d("VideoEffectParam", "成功解析到 ${result.size} 个效果参数")
                result
            } catch (e: Exception) {
                Log.e("VideoEffectParam", "解析JSON失败: ${e.message}", e)
                Log.e("VideoEffectParam", "JSON内容: $jsonString")
                emptyList()
            }
        }
        
        /**
         * 根据效果名称查找对应的参数
         */
        fun findByName(params: List<VideoEffectParam>, name: String): VideoEffectParam? {
            return params.find { it.name == name }
        }
        
        /**
         * 检查资源文件是否存在且可用
         */
        fun isResourceAvailable(localUrl: String?): Boolean {
            if (localUrl.isNullOrEmpty()) return false
            val file = File(localUrl)
            return file.exists() && file.canRead() && file.length() > 0
        }
    }
}

/**
 * 效果名称常量
 */
object EffectNames {
    const val PIP = "画中画"
    const val FILTER = "滤镜"
    const val STICKER = "贴纸"
    const val MUSIC = "特效音"
    const val FRAME_DROP = "抽帧"
    const val BORDER = "边框"
    const val SWEEP_LIGHT = "扫光"
} 