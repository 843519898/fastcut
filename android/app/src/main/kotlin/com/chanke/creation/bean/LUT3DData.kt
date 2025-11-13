package com.chanke.creation.bean

/**
 * 3D LUT数据类
 */
data class LUT3DData(
    val lutData: FloatArray,  // RGB数据，按R、G、B顺序排列
    val size: Int             // LUT尺寸（例如33表示33x33x33）
) {
    override fun equals(other: Any?): Boolean {
        if (this === other) return true
        if (javaClass != other?.javaClass) return false
        other as LUT3DData
        if (!lutData.contentEquals(other.lutData)) return false
        if (size != other.size) return false
        return true
    }

    override fun hashCode(): Int {
        var result = lutData.contentHashCode()
        result = 31 * result + size
        return result
    }
}

