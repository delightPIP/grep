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
    fun 열어둔자세히보기가그번호일때_찾으면_출력줄대신새로온그것을고르는지() {
        // given: 출력 줄은 연 때 모습으로 남고 core가 열어 둔 자세히 보기만 새로 준다(ARC-011 규칙 9)
        val state = TerminalUiState(
            blocks = listOf(block("a", detail(7, "처리 중"))),
            openedDetail = detail(7, "처리 끝"),
        )

        // when
        val found = latestItemDetail(state, 7)

        // then
        assertEquals("처리 끝", found?.title)
    }

    @Test
    fun 열어둔자세히보기가다른번호일때_찾으면_그번호의마지막줄을고르는지() {
        // given
        val state = TerminalUiState(
            blocks = listOf(block("a", detail(7, "7번 줄"))),
            openedDetail = detail(8, "8번"),
        )

        // when
        val found = latestItemDetail(state, 7)

        // then
        assertEquals("7번 줄", found?.title)
    }

    @Test
    fun 아직자세히보기줄이없을때_찾으면_null인지() {
        // given & when & then
        assertNull(latestItemDetail(TerminalUiState(blocks = listOf(block("a", detail(8, "다른 자료")))), 7))
    }
}
