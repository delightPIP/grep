package com.unwrap.grep.feature.terminal.adapter

import com.unwrap.grep.feature.terminal.ui.TerminalEntryUi
import org.junit.Assert.assertEquals
import org.junit.Test

class TerminalShareFailedTest {
    private val limits = """{"handoffInstant":5,"handoffFirstPage":10,"importMax":200,"uploadMaxMegabytes":20}"""

    @Test
    fun 공유로끝내저장하지못한줄일때_디코드하면_iOS와같은건수줄과이름이유줄인지() {
        // given
        val line = """{"kind":"shareFailed","items":[
            {"name":"a.zip","reason":{"kind":"unsupportedFormat","fileExtension":"zip"}},
            {"name":"https://a.com","reason":{"kind":"disconnected"}}]}"""

        // when
        val entries = decodeTerminalState("""{"limits":$limits,"lines":[$line]}""").blocks.single().entries

        // then
        assertEquals("공유로 저장 못 함 2건", (entries[0] as TerminalEntryUi.TextLine).emphasis)
        assertEquals(
            listOf("a.zip · 받지 않는 형식 (.zip)", "https://a.com · 연결 끊김"),
            entries.drop(1).map { (it as TerminalEntryUi.PlainLine).text },
        )
    }
}
