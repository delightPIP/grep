package com.unwrap.grep.feature.terminal.ui

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class TerminalItemDetailPaneTest {
    private fun detail(number: Int, title: String) = TerminalEntryUi.ItemDetail(
        number = number,
        title = title,
        isPicked = false,
        rows = emptyList(),
        bodyHead = null,
        body = null,
        bodyExpandedInitially = false,
        noBodyReason = null,
        originalUrl = null,
        actions = emptyList(),
    )

    private fun block(id: String, vararg entries: TerminalEntryUi) = TerminalBlockUi(id, prompt = null, failed = false, entries = entries.toList())

    @Test
    fun 같은번호의자세히보기가여러번있을때_찾으면_마지막줄을고르는지() {
        // given
        val state = TerminalUiState(
            blocks = listOf(
                block("a", detail(7, "처리 중")),
                block("b", detail(8, "다른 자료")),
                block("c", detail(7, "처리 끝")),
            ),
        )

        // when
        val found = latestItemDetail(state, 7)

        // then
        assertEquals("처리 끝", found?.title)
    }

    @Test
    fun 아직자세히보기줄이없을때_찾으면_null인지() {
        // given & when & then
        assertNull(latestItemDetail(TerminalUiState(blocks = listOf(block("a", detail(8, "다른 자료")))), 7))
    }
}
