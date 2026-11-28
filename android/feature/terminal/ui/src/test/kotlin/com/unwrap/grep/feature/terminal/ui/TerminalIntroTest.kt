package com.unwrap.grep.feature.terminal.ui

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class TerminalIntroTest {
    private fun block(vararg entries: TerminalEntryUi) =
        TerminalBlockUi(id = "b", prompt = null, failed = false, entries = entries.toList())

    @Test
    fun 출력이아직없을때_머리를보면_보이고자료건수를쓰는지() {
        // given & when
        val state = TerminalUiState(itemCount = 1234)

        // then
        assertTrue(state.showsIntro)
        assertEquals("자료 1,234건", state.itemCountLine)
    }

    @Test
    fun 명령을친뒤에도_머리를보면_그대로보이는지() {
        // given & when
        val state = TerminalUiState(
            itemCount = 12,
            blocks = listOf(block(TerminalEntryUi.TextLine(TerminalTone.ERROR, "✗", "없는 명령:", " 찻기"))),
        )

        // then
        assertTrue(state.showsIntro)
    }

    @Test
    fun 자료0건첫화면일때_머리를보면_빼는지() {
        // given & when
        val state = TerminalUiState(itemCount = 0, blocks = listOf(block(TerminalEntryUi.Welcome)))

        // then
        assertFalse(state.showsIntro)
    }

    @Test
    fun 건수를아직모를때_머리를보면_자료줄을빼는지() {
        // given & when & then
        assertNull(TerminalUiState(itemCount = null).itemCountLine)
    }
}
