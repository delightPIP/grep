package com.unwrap.grep.feature.terminal.adapter

import com.unwrap.grep.feature.terminal.ui.TerminalMoleAction
import com.unwrap.grep.feature.terminal.ui.TerminalMoleCue
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class TerminalMoleDecoderTest {
    private val limits = """{"handoffInstant":5,"handoffFirstPage":10,"importMax":200,"uploadMaxMegabytes":20}"""

    private fun state(mole: String?) =
        decodeTerminalState("""{"limits":$limits,"lines":[]${if (mole == null) "" else ""","mole":$mole"""}}""")

    @Test
    fun core가두더지동작을줄때_디코드하면_동작과차례번호를옮기는지() {
        // given & when
        val seek = state("""{"action":"seek","seq":3}""")
        val error = state("""{"action":"error","seq":4}""")

        // then
        assertEquals(TerminalMoleCue(TerminalMoleAction.SEEK, 3), seek.mole)
        assertEquals(TerminalMoleCue(TerminalMoleAction.ERROR, 4), error.mole)
    }

    @Test
    fun 두더지동작이없거나null이거나모르는동작일때_디코드하면_비워두는지() {
        // given & when & then
        assertNull(state(null).mole)
        assertNull(state("null").mole)
        assertNull(state("""{"action":"dance","seq":1}""").mole)
    }
}

class TerminalDropConfirmDecoderTest {
    private val limits = """{"handoffInstant":5,"handoffFirstPage":10,"importMax":200,"uploadMaxMegabytes":20}"""

    @Test
    fun 마지막줄이버리기확인일때_디코드하면_확인건수를두고다음줄이오면비우는지() {
        // given
        val waiting = """{"limits":$limits,"lines":[{"kind":"prompt","text":"버리기 3 9"},{"kind":"dropConfirm","total":2}]}"""
        val answered = """{"limits":$limits,"lines":[{"kind":"prompt","text":"버리기 3 9"},{"kind":"dropConfirm","total":2},
            {"kind":"prompt","text":"취소"},{"kind":"cancelled"}]}"""

        // when & then
        assertEquals(2, decodeTerminalState(waiting).dropConfirmTotal)
        assertNull(decodeTerminalState(answered).dropConfirmTotal)
    }
}
