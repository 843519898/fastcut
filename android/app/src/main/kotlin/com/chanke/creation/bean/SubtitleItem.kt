package com.chanke.creation.bean

import android.util.Log
import org.json.JSONObject

/**
 * 字幕项数据类
 */
data class SubtitleItem(
    val index: Int,
    val start: String,
    val end: String,
    val text: String
) {
    // 将时间字符串转换为毫秒
    fun getStartTimeMs(): Long = timeStringToMs(start)
    fun getEndTimeMs(): Long = timeStringToMs(end)
    
    companion object {
        private fun timeStringToMs(timeStr: String): Long {
            // 格式: "00:00:00,120"
            val parts = timeStr.split(":")
            if (parts.size != 3) return 0L
            
            val hours = parts[0].toLongOrNull() ?: 0L
            val minutes = parts[1].toLongOrNull() ?: 0L
            val secondsAndMs = parts[2].split(",")
            val seconds = secondsAndMs[0].toLongOrNull() ?: 0L
            val milliseconds = if (secondsAndMs.size > 1) secondsAndMs[1].toLongOrNull() ?: 0L else 0L
            
            return hours * 3600000L + minutes * 60000L + seconds * 1000L + milliseconds
        }
    }
}

/**
 * 字体描边配置
 */
data class FontOutline(
    val color: String,
    val width: Int
)

/**
 * 字体默认配置
 */
data class FontDefault(
    val color: String,
    val id: String,
    val outline1: FontOutline?,
    val texture: String?,
    val type: String,
    val version: Int,
    val localFont: String?
)

/**
 * 字幕数据类
 */
data class SubtitleData(
    val subtitles: List<SubtitleItem>,
    val fontDefault: FontDefault
) {
    companion object {
        fun fromJson(jsonString: String): SubtitleData? {
            return try {
                val jsonObject = JSONObject(jsonString)
                
                // 解析字幕列表
                val subtitlesArray = jsonObject.getJSONArray("subtitles")
                val subtitlesList = mutableListOf<SubtitleItem>()
                
                for (i in 0 until subtitlesArray.length()) {
                    val subtitleObj = subtitlesArray.getJSONObject(i)
                    val subtitleItem = SubtitleItem(
                        index = subtitleObj.getInt("index"),
                        start = subtitleObj.getString("start"),
                        end = subtitleObj.getString("end"),
                        text = subtitleObj.getString("text")
                    )
                    subtitlesList.add(subtitleItem)
                }
                
                // 解析字体配置
                val fontObj = jsonObject.getJSONObject("font_default")
                val outline1Obj = fontObj.optJSONObject("outline1")
                val outline1 = if (outline1Obj != null) {
                    FontOutline(
                        color = outline1Obj.getString("color"),
                        width = outline1Obj.getInt("width")
                    )
                } else null
                
                // 检查是否是系统字体格式
                val isSystemFont = fontObj.optString("type") == "系统"
                
                val fontDefault = if (isSystemFont) {
                    // 使用系统默认字体设置
                    FontDefault(
                        color = fontObj.optString("color", "#FFFFFF"),
                        id = "-1",
                        outline1 = outline1,
                        texture = "",
                        type = "系统",
                        version = fontObj.optInt("version", 1),
                        localFont = null  // 系统字体不需要指定localFont
                    )
                } else {
                    FontDefault(
                        color = fontObj.getString("color"),
                        id = fontObj.getString("id"),
                        outline1 = outline1,
                        texture = fontObj.optString("texture"),
                        type = fontObj.getString("type"),
                        version = fontObj.getInt("version"),
                        localFont = fontObj.optString("localFont")
                    )
                }
                
                SubtitleData(subtitlesList, fontDefault)
                
            } catch (e: Exception) {
                Log.e("SubtitleData", "解析字幕JSON失败", e)
                null
            }
        }
    }
}