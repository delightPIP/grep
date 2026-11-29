package com.unwrap.grep.feature.terminal.adapter

import com.unwrap.grep.feature.terminal.ui.TerminalConfirmUi
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class TerminalConfirmDecoderTest {
    private val limits = """{"handoffInstant":5,"handoffFirstPage":10,"importMax":200,"uploadMaxMegabytes":20}"""

    private fun last(vararg lines: String) =
        decodeTerminalState("""{"limits":$limits,"lines":[${lines.joinToString(",")}]}""").pendingConfirm

    @Test
    fun 마지막줄이확인질문일때_디코드하면_질문과실행낱말을싣는지() {
        // given & when & then
        assertEquals(
            TerminalConfirmUi("끊기? Claude (다시 연결하려면 처음부터)", "끊기"),
            last("""{"kind":"prompt","text":"연결 끊기 1"}""", """{"kind":"disconnectConfirm","client":"Claude"}"""),
        )
        assertEquals("비우기", last("""{"kind":"binEmptyConfirm","total":4}""")?.word)
        assertEquals("로그아웃", last("""{"kind":"signOutEverywhereConfirm","count":2}""")?.word)
        assertEquals("버리기", last("""{"kind":"dropConfirm","total":3}""")?.word)
    }

    @Test
    fun 답한뒤이거나넘기기확인일때_디코드하면_확인질문이없는지() {
        // given & when & then
        assertNull(last("""{"kind":"binEmptyConfirm","total":4}""", """{"kind":"prompt","text":"취소"}""", """{"kind":"cancelled"}"""))
        assertNull(last("""{"kind":"handoffConfirm","total":23}"""))
    }
}
