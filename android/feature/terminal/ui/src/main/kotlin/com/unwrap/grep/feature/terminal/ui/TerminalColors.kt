package com.unwrap.grep.feature.terminal.ui

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color

// web/styles/tokens.css (dark / light, COM-012, U16-B-05)
internal val SurfaceColor: Color @Composable get() = if (isSystemInDarkTheme()) Color(0xFF14171C) else Color(0xFFFBFBF8)
internal val SurfaceRaisedColor: Color @Composable get() = if (isSystemInDarkTheme()) Color(0xFF1C2027) else Color(0xFFF0F1EC)
internal val LineColor: Color @Composable get() = if (isSystemInDarkTheme()) Color(0xFF2E343D) else Color(0xFFD6D9D1)
internal val InkColor: Color @Composable get() = if (isSystemInDarkTheme()) Color(0xFFE7E9EC) else Color(0xFF1B1E23)
internal val InkMutedColor: Color @Composable get() = if (isSystemInDarkTheme()) Color(0xFF99A2AD) else Color(0xFF5B636C)
internal val PromptColor: Color @Composable get() = if (isSystemInDarkTheme()) Color(0xFF7FE0A3) else Color(0xFF13723F)
internal val CommandColor: Color @Composable get() = if (isSystemInDarkTheme()) Color(0xFF86C8FF) else Color(0xFF0A5C9E)
internal val NoticeColor: Color @Composable get() = if (isSystemInDarkTheme()) Color(0xFFF2C86B) else Color(0xFF835600)
internal val DangerColor: Color @Composable get() = if (isSystemInDarkTheme()) Color(0xFFFF8F86) else Color(0xFFB0281F)
internal val SelectColor: Color @Composable get() = if (isSystemInDarkTheme()) Color(0xFF1F3A52) else Color(0xFFD4E5F4)
