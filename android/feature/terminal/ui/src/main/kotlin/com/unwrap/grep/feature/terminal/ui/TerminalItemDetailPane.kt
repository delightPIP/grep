package com.unwrap.grep.feature.terminal.ui

import androidx.compose.runtime.Composable

/**
 * 터미널 밖(보관함 자세히 보기 칸, #223)에서 쓰는 자세히 보기. 터미널 상태에서 그 번호의 마지막 `itemDetail` 줄을 찾아
 * 터미널과 같은 모양으로 그린다(웹 `latestDetail`). 처리가 끝나 다시 온 줄이 있으면 그것이 마지막이다.
 * 아직 줄이 오지 않았으면 `· 여는 중`. 칩을 누르면 `onCommand(명령)`을 부른다.
 */
@Composable
fun TerminalItemDetailPane(state: TerminalUiState, number: Int, onCommand: (String) -> Unit) {
    val detail = latestItemDetail(state, number)
    if (detail == null) {
        TerminalTextLine(TerminalEntryUi.TextLine(TerminalTone.MUTED, "·", "여는 중"))
        return
    }
    ItemDetailBlock(entry = detail, onChip = { onCommand(it.command) })
}

/** 그 번호의 마지막 자세히 보기 줄. 없으면 null. */
internal fun latestItemDetail(state: TerminalUiState, number: Int): TerminalEntryUi.ItemDetail? =
    state.blocks.asReversed().asSequence()
        .flatMap { it.entries.asReversed().asSequence() }
        .filterIsInstance<TerminalEntryUi.ItemDetail>()
        .firstOrNull { it.number == number }
