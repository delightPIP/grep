package com.unwrap.grep.feature.loggedin.ui

import androidx.compose.runtime.Composable

// 설정 탭에서 터미널 명령을 부르는 행(#225, ARC-008 휴지통, AUT 로그아웃 모든기기, 시안 26).
// 문구는 웹 `settings.tsx`와 같다. 동작은 `onRun(명령)` 하나로 보낸다. 어댑터가 명령을 터미널에서 실행하고
// 터미널 탭으로 옮긴다. 휴지통 목록과 모든 기기 로그아웃 확인은 터미널 줄이 그린다(탭 안에 따로 만들지 않는다).

/** 터미널 명령. 웹 `settings.tsx`가 보내는 것과 같다. */
internal object SettingsCommands {
    const val TRASH = "휴지통"
    const val SIGN_OUT_EVERYWHERE = "로그아웃 모든기기"
}

/** 계정 구역의 `모든 기기 로그아웃` 행. 확인은 터미널의 `로그아웃? 모든 기기` 줄에서 받는다. */
@Composable
internal fun SettingsSignOutEverywhereRow(onRun: (String) -> Unit) {
    GrepSettingRow(
        label = "모든 기기 로그아웃",
        sub = "AI 도구 연결도 끊김",
        actionLabel = "모든 기기",
        actionKind = GrepButtonKind.DANGER,
        actionTestTag = "settingsSignOutEverywhere",
        onAction = { onRun(SettingsCommands.SIGN_OUT_EVERYWHERE) },
    )
}

/** `자료` 구역의 휴지통 행. 열면 터미널에 휴지통 목록이 뜬다. 구역 이름은 STATE 2026-11-26 결정대로 `자료`(Q-13). */
@Composable
internal fun SettingsTrashSection(onRun: (String) -> Unit) {
    SectionHeader("자료")
    GrepSettingRow(
        label = "휴지통",
        sub = "30일 뒤 영구 삭제",
        actionLabel = "열기",
        actionTestTag = "settingsTrash",
        onAction = { onRun(SettingsCommands.TRASH) },
    )
}
