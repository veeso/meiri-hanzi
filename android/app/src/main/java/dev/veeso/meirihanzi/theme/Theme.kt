// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.theme

import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.LocalActivity
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.toArgb
import dev.veeso.meirihanzi.data.Appearance

val Vermilion = Color(0xFFDE2910)

private val Ivory = Color(0xFFFBF7F0)
private val Ink = Color(0xFF1F1B18)
private val DarkPaper = Color(0xFF26211D)
private val Night = Color(0xFF161311)
private val LightInk = Color(0xFFF4EDE3)

private val light = lightColorScheme(
    primary = Vermilion,
    onPrimary = Color.White,
    secondary = Ink,
    onSecondary = Color.White,
    tertiary = Vermilion,
    secondaryContainer = Color(0xFFF8DAD4),
    onSecondaryContainer = Color(0xFF4A0D03),
    background = Ivory,
    onBackground = Ink,
    surface = Ivory,
    onSurface = Ink,
    surfaceVariant = Color(0xFFEFE8DD),
    onSurfaceVariant = Color(0xFF655D54),
    surfaceContainerLowest = Color.White,
    surfaceContainerLow = Color.White,
    surfaceContainer = Color(0xFFF4EEE4),
    surfaceContainerHigh = Color.White,
    surfaceContainerHighest = Color(0xFFEFE8DD),
    outline = Color(0xFF8A8077),
    outlineVariant = Color(0xFFDDD4C7),
)

private val dark = darkColorScheme(
    primary = Vermilion,
    onPrimary = Color.White,
    secondary = LightInk,
    onSecondary = Night,
    tertiary = Vermilion,
    secondaryContainer = Color(0xFF5A1B11),
    onSecondaryContainer = Color(0xFFFFDAD3),
    background = Night,
    onBackground = LightInk,
    surface = Night,
    onSurface = LightInk,
    surfaceVariant = Color(0xFF332D27),
    onSurfaceVariant = Color(0xFFBBB0A4),
    surfaceContainerLowest = DarkPaper,
    surfaceContainerLow = DarkPaper,
    surfaceContainer = Color(0xFF1F1B18),
    surfaceContainerHigh = DarkPaper,
    surfaceContainerHighest = Color(0xFF332D27),
    outline = Color(0xFF938879),
    outlineVariant = Color(0xFF423B33),
)

/** Warm ivory or near black with vermilion accents, following the chosen appearance. */
@Composable
fun MeiriTheme(appearance: Appearance, content: @Composable () -> Unit) {
    val isDark = when (appearance) {
        Appearance.SYSTEM -> isSystemInDarkTheme()
        Appearance.LIGHT -> false
        Appearance.DARK -> true
    }
    val activity = LocalActivity.current as? ComponentActivity
    // The system bar icons follow the app's appearance, which can differ from the system's.
    LaunchedEffect(activity, isDark) {
        val style = if (isDark) {
            SystemBarStyle.dark(Color.Transparent.toArgb())
        } else {
            SystemBarStyle.light(Color.Transparent.toArgb(), Color.Transparent.toArgb())
        }
        activity?.enableEdgeToEdge(statusBarStyle = style, navigationBarStyle = style)
    }
    MaterialTheme(colorScheme = if (isDark) dark else light, content = content)
}
