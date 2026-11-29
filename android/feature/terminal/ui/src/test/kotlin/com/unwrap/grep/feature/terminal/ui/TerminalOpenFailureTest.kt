package com.unwrap.grep.feature.terminal.ui

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class TerminalOpenFailureTest {
    private fun block(prompt: String, vararg entries: TerminalEntryUi) = TerminalBlockUi(prompt, prompt, false, entries.toList())

    @Test
    fun 열기가없는번호로끝났을때_칸을보면_여는중대신실패줄인지() {
        // given
        val notFound = TerminalEntryUi.TextLine(TerminalTone.ERROR, "✗", "없는 번호: 999")
        val state = TerminalUiState(blocks = listOf(block("열기 999", notFound)))

        // when
        val lines = openFailureLines(state, 999)

        // then
        assertEquals(listOf(notFound), lines)
    }

    @Test
    fun 열기에아직답이없거나다른번호일때_칸을보면_실패줄이없는지() {
        // given & when & then
        assertTrue(openFailureLines(TerminalUiState(blocks = listOf(block("열기 7"))), 7).isEmpty())
        assertTrue(openFailureLines(TerminalUiState(blocks = listOf(block("열기 8", TerminalEntryUi.TextLine(TerminalTone.ERROR, "✗", "x")))), 7).isEmpty())
    }
}
