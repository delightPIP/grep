package com.unwrap.grep.feature.loggedin.ui

import androidx.compose.runtime.Composable

/**
 * AI 도구 연결 구역(ACC-002, #224가 채운다). 지금은 #217 전과 같게 `준비 중` 행만 그린다.
 * 끊기는 `onRun("연결 끊기 <번호>")`로 보낸다.
 */
@Composable
internal fun SettingsConnectionsSection(
    @Suppress("UNUSED_PARAMETER") connections: List<SettingsConnectionRow>,
    @Suppress("UNUSED_PARAMETER") onRun: (String) -> Unit,
) {
    SectionHeader("AI 도구 연결")
    GrepSettingRow(label = "연결 목록", sub = "연결 주소 · 끊기 · 준비 중")
}
