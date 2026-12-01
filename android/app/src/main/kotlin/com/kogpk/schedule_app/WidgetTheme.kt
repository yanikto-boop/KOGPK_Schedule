package com.kogpk.schedule_app

import android.content.SharedPreferences

data class WidgetPalette(
    val bgRes: Int,
    val numBgRes: Int,
    val primary: Int,
    val text: Int,
    val dim: Int,
)

object WidgetTheme {
    fun of(prefs: SharedPreferences): WidgetPalette =
        when (prefs.getString("w_theme", "github")) {
            "amoled" -> WidgetPalette(
                bgRes = R.drawable.widget_bg_amoled,
                numBgRes = R.drawable.widget_num_bg_amoled,
                primary = 0xFF6366F1.toInt(),
                text = 0xFFF3F4F6.toInt(),
                dim = 0xFF9CA3AF.toInt(),
            )
            "light" -> WidgetPalette(
                bgRes = R.drawable.widget_bg_light,
                numBgRes = R.drawable.widget_num_bg_light,
                primary = 0xFF2563EB.toInt(),
                text = 0xFF111827.toInt(),
                dim = 0xFF4B5563.toInt(),
            )
            "emerald" -> WidgetPalette(
                bgRes = R.drawable.widget_bg_emerald,
                numBgRes = R.drawable.widget_num_bg_emerald,
                primary = 0xFF10B981.toInt(),
                text = 0xFFECFDF5.toInt(),
                dim = 0xFF6EE7B7.toInt(),
            )
            "sunset" -> WidgetPalette(
                bgRes = R.drawable.widget_bg_sunset,
                numBgRes = R.drawable.widget_num_bg_sunset,
                primary = 0xFFF472B6.toInt(),
                text = 0xFFFDF2F8.toInt(),
                dim = 0xFFC4B5FD.toInt(),
            )
            else -> WidgetPalette(
                bgRes = R.drawable.widget_bg,
                numBgRes = R.drawable.widget_num_bg,
                primary = 0xFF4F8CFF.toInt(),
                text = 0xFFE6EDF3.toInt(),
                dim = 0xFF8B949E.toInt(),
            )
        }
}
