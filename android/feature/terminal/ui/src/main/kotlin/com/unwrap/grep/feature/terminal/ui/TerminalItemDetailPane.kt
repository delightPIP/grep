package com.unwrap.grep.feature.terminal.ui

import androidx.compose.runtime.Composable

/**
 * 터미널 밖(보관함 자세히 보기 칸, #223)에서 쓰는 자세히 보기. core가 열어 둔 자세히 보기가 그 번호면 그것을,
 * 아니면 그 번호의 마지막 `itemDetail` 줄을 터미널과 같은 모양으로 그린다(웹 `latestDetail`).
 * 열어 둔 자세히 보기는 처리가 끝나면 새로 온다(ARC-011 규칙 9).
 * 아직 줄이 오지 않았으면 `· 여는 중`. 칩을 누르면 `onCommand(명령)`을 부른다.
 */
@Composable
fun TerminalItemDetailPane(state: TerminalUiState, number: Int, onCommand: (String) -> Unit) {
    val detail = latestItemDetail(state, number)
    if (detail == null) {
        // AOS-7: `열기 N`이 실패로 끝났으면 그 줄(`✗ 없는 번호` 등)을 보이고, 아직이면 `· 여는 중`.
        val failure = openFailureLines(state, number)
        if (failure.isEmpty()) {
            TerminalTextLine(TerminalEntryUi.TextLine(TerminalTone.MUTED, "·", "여는 중"))
        } else {
            failure.forEach { TerminalTextLine(it) }
        }
        return
    }
    ItemDetailBlock(entry = detail, onChip = { onCommand(it.command) })
}

/** 열어 둔 자세히 보기가 그 번호면 그것, 아니면 그 번호의 마지막 자세히 보기 줄. 없으면 null. */
internal fun latestItemDetail(state: TerminalUiState, number: Int): TerminalEntryUi.ItemDetail? =
    state.openedDetail?.takeIf { it.number == number } ?: state.blocks.asReversed().asSequence()
        .flatMap { it.entries.asReversed().asSequence() }
        .filterIsInstance<TerminalEntryUi.ItemDetail>()
        .firstOrNull { it.number == number }

/** 마지막 `열기 <번호>` 블록이 자세히 보기 없이 끝났으면 그 블록의 글 줄들(실패 문구). 아직 답이 없으면 빈 목록. */
internal fun openFailureLines(state: TerminalUiState, number: Int): List<TerminalEntryUi.TextLine> {
    val block = state.blocks.lastOrNull { it.prompt?.trim() == "열기 $number" } ?: return emptyList()
    if (block.entries.any { it is TerminalEntryUi.ItemDetail }) return emptyList()
    return block.entries.filterIsInstance<TerminalEntryUi.TextLine>()
}
