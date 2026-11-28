package com.unwrap.grep.feature.loggedin.ui

import androidx.compose.runtime.Composable

// 설정 탭에서 터미널 명령을 부르는 행(#225가 채운다). 지금은 #217 전과 같게 `준비 중`으로 그린다.
// 동작은 `onRun(명령)` 하나로 보낸다. 어댑터가 명령을 터미널에 넣어 실행하고 터미널 탭으로 옮긴다.

/** 계정 구역의 `모든 기기 로그아웃` 행. */
@Composable
internal fun SettingsSignOutEverywhereRow(@Suppress("UNUSED_PARAMETER") onRun: (String) -> Unit) {
    GrepSettingRow(
        label = "모든 기기 로그아웃",
        sub = "AI 도구 연결도 끊김 · 준비 중",
        actionLabel = "모든 기기",
        actionKind = GrepButtonKind.DANGER,
        actionTestTag = "settingsFuture_signOutAll",
    )
}

/** 자료 구역의 `휴지통` 행. */
@Composable
internal fun SettingsTrashSection(@Suppress("UNUSED_PARAMETER") onRun: (String) -> Unit) {
    SectionHeader("자료")
    GrepSettingRow(
        label = "휴지통",
        sub = "30일 뒤 영구 삭제 · 준비 중",
        actionLabel = "열기",
        actionTestTag = "settingsFuture_trash",
    )
}
