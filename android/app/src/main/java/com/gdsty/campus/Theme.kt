package com.gdsty.campus

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color

/** 浅色 / 深色两套配色，跟随系统或用户手动切换。 */
data class Palette(
    val bg: Color,
    val card: Color,
    val ink: Color,
    val secondary: Color,
    val hairline: Color,
    val accent: Color,
    val accentSoft: Color
)

val LightPalette = Palette(
    bg = Color(0xFFF4F6F8),
    card = Color(0xFFFFFFFF),
    ink = Color(0xFF23272E),
    secondary = Color(0xFF737A85),
    hairline = Color(0xFFDCE1E7),
    accent = Color(0xFF4E6C99),
    accentSoft = Color(0xFFE8EEF7)
)

val DarkPalette = Palette(
    bg = Color(0xFF12141A),
    card = Color(0xFF1B1F26),
    ink = Color(0xFFEDEFF3),
    secondary = Color(0xFF9AA2AE),
    hairline = Color(0xFF2C313A),
    accent = Color(0xFF8CB0E0),
    accentSoft = Color(0xFF232B38)
)

val LocalPalette = staticCompositionLocalOf { LightPalette }
val LocalIsDark = staticCompositionLocalOf { false }

@Composable
fun CampusTheme(mode: String, content: @Composable () -> Unit) {
    val dark = when (mode) {
        "dark" -> true
        "light" -> false
        else -> isSystemInDarkTheme()
    }
    val palette = if (dark) DarkPalette else LightPalette
    val scheme = if (dark) {
        darkColorScheme(
            primary = palette.accent,
            onPrimary = Color(0xFF0F1218),
            background = palette.bg,
            onBackground = palette.ink,
            surface = palette.card,
            onSurface = palette.ink,
            surfaceVariant = palette.accentSoft,
            onSurfaceVariant = palette.secondary,
            outline = palette.hairline,
            error = Color(0xFFF0A04B)
        )
    } else {
        lightColorScheme(
            primary = palette.accent,
            onPrimary = Color.White,
            background = palette.bg,
            onBackground = palette.ink,
            surface = palette.card,
            onSurface = palette.ink,
            surfaceVariant = palette.accentSoft,
            onSurfaceVariant = palette.secondary,
            outline = palette.hairline,
            error = Color(0xFFC9762B)
        )
    }
    CompositionLocalProvider(LocalPalette provides palette, LocalIsDark provides dark) {
        MaterialTheme(colorScheme = scheme, content = content)
    }
}
