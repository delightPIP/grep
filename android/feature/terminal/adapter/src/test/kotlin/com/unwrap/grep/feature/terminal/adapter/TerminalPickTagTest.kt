package com.unwrap.grep.feature.terminal.adapter

import com.unwrap.grep.feature.terminal.ui.TerminalEntryUi
import org.junit.Assert.assertEquals
import org.junit.Test

class TerminalPickTagTest {
    private val limits = """{"handoffInstant":5,"handoffFirstPage":10,"importMax":200,"uploadMaxMegabytes":20}"""

    @Test
    fun 자료종류마다_선택낱말을만들면_웹과같은종류낱말과번호인지() {
        // given & when & then
        assertEquals("example.com 3", pickTag(3, "link", "example.com", "가이드"))
        assertEquals("링크 4", pickTag(4, "link", null, "가이드"))
        assertEquals("글 12", pickTag(12, "text", null, "메모"))
        assertEquals("PDF 25", pickTag(25, "file", "pdf", "보고서.pdf"))
        assertEquals("PNG 26", pickTag(26, "file", null, "화면.png"))
        assertEquals("파일 27", pickTag(27, "file", null, "이름없음"))
    }

    @Test
    fun 선택이있을때_디코드하면_선택칩에종류낱말을싣는지() {
        // given
        val json = """{"limits":$limits,"lines":[],"selection":[
            {"number":25,"title":"보고서.pdf","kind":"file","source":"pdf"},{"number":12,"title":"메모","kind":"text","source":null}]}"""

        // when
        val state = decodeTerminalState(json)

        // then
        assertEquals(listOf("PDF 25", "글 12"), state.selection.map { it.tag })
    }

    @Test
    fun 시점이여러주에걸칠때_디코드하면_주마다구분선을넣는지() {
        // given 지난달(10/1~10/31) 중 10/28(화)·10/27(월)과 10/20(월) 저장
        val period = """{"label":"지난달","from":"2026-09-30T15:00:00Z","to":"2026-10-31T15:00:00Z"}"""
        fun item(number: Int, savedAt: String) =
            """{"number":$number,"kind":"text","title":"메모 $number","source":null,"status":"ready","tags":[],"savedAt":"$savedAt"}"""
        val line = """{"kind":"recentList","hasMore":false,"total":3,"period":$period,"items":[
            ${item(3, "2026-10-28T01:00:00Z")},${item(2, "2026-10-27T01:00:00Z")},${item(1, "2026-10-20T01:00:00Z")}]}"""

        // when
        val entries = decodeTerminalState("""{"limits":$limits,"lines":[$line]}""").blocks.single().entries

        // then
        assertEquals("3건 · 지난달 (10/1~10/31)", (entries[0] as TerminalEntryUi.ItemList).header)
        assertEquals("── 10/26~11/1 ──", (entries[1] as TerminalEntryUi.PlainLine).text)
        assertEquals(listOf(3, 2), (entries[2] as TerminalEntryUi.ItemList).items.map { it.number })
        assertEquals("── 10/19~10/25 ──", (entries[3] as TerminalEntryUi.PlainLine).text)
        assertEquals(listOf(1), (entries[4] as TerminalEntryUi.ItemList).items.map { it.number })
    }
}
