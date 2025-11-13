package com.chanke.creation.bean

data class EffectSettings(
    // 对应Activity中的命名
    var applyPip: Boolean = false,
    var applySticker: Boolean = false,
    var applyFilter: Boolean = false,
    var applyFrameDrop: Boolean = false,
    var applyBorder: Boolean = false,
    var applySweepLight: Boolean = false,
    var applySubtitle: Boolean = false,
    var applyWatermark: Boolean = false
)