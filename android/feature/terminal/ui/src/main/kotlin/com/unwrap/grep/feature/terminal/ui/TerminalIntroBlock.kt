package com.unwrap.grep.feature.terminal.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.unit.dp

/**
 * 출력 맨 위 터미널 머리(COM-009 규칙 5, 웹 `TerminalIntro`, iOS `TerminalIntroView`).
 * 두더지 머리 아래에 `· 자료 N건`(건수를 모르면 뺌)과 `· 명령 전체: 도움말` 칩(누르면 바로 실행, MOB-002)을 둔다.
 */
@Composable
internal fun TerminalIntroBlock(itemCountLine: String?, onSubmit: (String) -> Unit) {
    Column(
        modifier = Modifier.testTag("terminalIntro"),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        TerminalHeadBanner()
        Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
            itemCountLine?.let { TerminalTextLine(TerminalEntryUi.TextLine(TerminalTone.INFO, "·", it)) }
            TerminalChipLine(
                line = TerminalEntryUi.ChipLine(
                    prefix = "명령 전체: ",
                    chips = listOf(TerminalChipUi(label = "도움말", command = "도움말")),
                    tone = TerminalTone.INFO,
                ),
                onChip = { onSubmit(it.command) },
            )
        }
    }
}
