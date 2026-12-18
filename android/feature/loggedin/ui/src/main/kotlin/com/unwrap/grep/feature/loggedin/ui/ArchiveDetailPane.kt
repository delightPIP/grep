package com.unwrap.grep.feature.loggedin.ui

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.unit.dp

/**
 * 보관함 자세히 보기 칸(ARC-011 규칙 6·9·10, 웹 `DetailPane`). 휴대폰은 좁아서 웹의 좁은 화면처럼 칸이 목록을 대신하고,
 * `닫기`나 뒤로 가기로 닫는다. 닫기는 화면에서만 닫고 명령은 남기지 않는다(규칙 14).
 * 내용은 조립 쪽이 넣는다(터미널의 자세히 보기 그리기를 다시 쓴다). 처리가 끝나 다시 온 `itemDetail` 줄이 있으면 그 내용이 된다.
 */
@Composable
internal fun ArchiveDetailPane(
    number: Int,
    onClose: () -> Unit,
    detailContent: @Composable (number: Int) -> Unit,
) {
    BackHandler(onBack = onClose)
    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(LoggedInPalette.Surface)
            // 목록 화면은 머리줄(`GrepTopBar`)이 상태 표시줄을 비키지만 이 칸에는 머리줄이 없다.
            .statusBarsPadding()
            .verticalScroll(rememberScrollState())
            .padding(horizontal = 16.dp, vertical = 8.dp)
            .testTag("archiveDetailPane"),
    ) {
        Box(
            modifier = Modifier
                .heightIn(min = 44.dp)
                .clickable(role = Role.Button, onClick = onClose)
                .padding(end = 12.dp),
            contentAlignment = Alignment.CenterStart,
        ) {
            MonoText(text = "닫기", color = LoggedInPalette.Command, bold = true, size = 13)
        }
        detailContent(number)
    }
}
