package com.unwrap.grep.feature.loggedin.ui

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color

/** 로그인 후 화면(탭바·보관함·설정) 공용 팔레트. 기기 설정(밝게/어둡게)을 따른다(COM-012, U16-B-05). */
internal object LoggedInPalette {
    val Surface: Color @Composable get() = if (isSystemInDarkTheme()) Color(0xFF14171C) else Color(0xFFFBFBF8)
    val SurfaceRaised: Color @Composable get() = if (isSystemInDarkTheme()) Color(0xFF1C2027) else Color(0xFFF0F1EC)
    val Line: Color @Composable get() = if (isSystemInDarkTheme()) Color(0xFF2E343D) else Color(0xFFD6D9D1)
    val Ink: Color @Composable get() = if (isSystemInDarkTheme()) Color(0xFFE7E9EC) else Color(0xFF1B1E23)
    val InkMuted: Color @Composable get() = if (isSystemInDarkTheme()) Color(0xFF99A2AD) else Color(0xFF5B636C)
    val Prompt: Color @Composable get() = if (isSystemInDarkTheme()) Color(0xFF7FE0A3) else Color(0xFF13723F)
    val Command: Color @Composable get() = if (isSystemInDarkTheme()) Color(0xFF86C8FF) else Color(0xFF0A5C9E)
    val Notice: Color @Composable get() = if (isSystemInDarkTheme()) Color(0xFFF2C86B) else Color(0xFF835600)
    val Danger: Color @Composable get() = if (isSystemInDarkTheme()) Color(0xFFFF8F86) else Color(0xFFB0281F)
    val Select: Color @Composable get() = if (isSystemInDarkTheme()) Color(0xFF1F3A52) else Color(0xFFD4E5F4)
}
