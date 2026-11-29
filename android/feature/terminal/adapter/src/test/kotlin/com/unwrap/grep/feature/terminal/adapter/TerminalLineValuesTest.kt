package com.unwrap.grep.feature.terminal.adapter

import com.unwrap.grep.feature.terminal.ui.TerminalEntryUi
import com.unwrap.grep.feature.terminal.ui.TerminalEntryUi.ChipLine
import com.unwrap.grep.feature.terminal.ui.TerminalEntryUi.TextLine
import com.unwrap.grep.feature.terminal.ui.TerminalReviseUi
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class TerminalLineValuesTest {
    private val limits = """{"handoffInstant":5,"handoffFirstPage":10,"importMax":200,"uploadMaxMegabytes":20}"""
    private val item = """{"number":7,"kind":"link","title":"결제 가이드","source":"a.com","status":"ready","tags":[],"savedAt":"2026-11-26T05:03:00Z"}"""
    private val lastMonth = """{"label":"지난달","from":"2026-09-30T15:00:00Z","to":"2026-10-31T15:00:00Z"}"""

    private fun entries(vararg lines: String): List<TerminalEntryUi> =
        decodeTerminalState("""{"limits":$limits,"lines":[${lines.joinToString(",")}]}""").blocks.flatMap { it.entries }

    @Test
    fun 오타제안이있을때_디코드하면_입력줄에찍기만하는제안칩과물음표가붙는지() {
        // given & when
        val result = entries("""{"kind":"unknownCommand","name":"찻기","suggestion":"찾기 결제"}""")

        // then
        assertEquals("없는 명령:", (result[0] as TextLine).emphasis)
        val hint = result[1] as ChipLine
        assertEquals("찾기 결제", hint.chips.single().command)
        assertFalse(hint.chips.single().submitsImmediately)
        assertEquals("?", hint.suffix)
    }

    @Test
    fun 시점이붙은찾기결과일때_디코드하면_머리에시점과한국날짜범위를쓰고찾아두기칩을빼는지() {
        // given & when
        val result = entries(
            """{"kind":"searchResult","query":{"text":"결제 지난달","words":"결제","tags":[]},"total":12,"items":[$item],"hasMore":true,"period":$lastMonth}""",
        )

        // then
        // 지난달은 여러 주에 걸쳐 머리 뒤에 주 구분선이 붙는다(웹 ListLines). 머리는 첫 항목이다.
        val list = result.first() as TerminalEntryUi.ItemList
        assertEquals("12건 중 1건 · 지난달 (10/1~10/31)", list.header)
    }

    @Test
    fun 시점없는찾기결과일때_디코드하면_찾아두기칩이바로실행으로붙는지() {
        // given & when
        val result = entries("""{"kind":"searchResult","query":{"text":"결제","words":"결제","tags":[]},"total":1,"items":[$item],"hasMore":false}""")

        // then
        assertEquals("1건", (result[0] as TerminalEntryUi.ItemList).header)
        val chip = (result[1] as ChipLine).chips.single()
        assertEquals("찾아두기 결제", chip.command)
        assertTrue(chip.submitsImmediately)
    }

    @Test
    fun 이미찾아둔검색어이거나같은블록에찾아두기결과가있을때_디코드하면_찾아두기칩을빼는지() {
        // given
        val saved = """{"kind":"searchResult","query":{"text":"결제","words":"결제","tags":[]},"total":1,"items":[$item],"hasMore":false,"isSavedSearch":true}"""
        val plain = """{"kind":"searchResult","query":{"text":"결제","words":"결제","tags":[]},"total":1,"items":[$item],"hasMore":false}"""

        // when
        val already = entries(saved)
        val afterGather = entries("""{"kind":"searchSaved","text":"결제","total":1,"already":false}""", plain)

        // then
        assertEquals(1, already.size)
        assertTrue(afterGather.none { it is ChipLine })
    }

    @Test
    fun 시점이붙은최근일때_디코드하면_찾기와같은머리를쓰고시점없으면머리가없는지() {
        // given & when
        val withPeriod = entries("""{"kind":"recentList","items":[$item],"hasMore":false,"total":3,"period":$lastMonth}""")
        val plain = entries("""{"kind":"recentList","items":[$item],"hasMore":false}""")

        // then
        assertEquals("3건 중 1건 · 지난달 (10/1~10/31)", (withPeriod.first() as TerminalEntryUi.ItemList).header)
        assertNull((plain.single() as TerminalEntryUi.ItemList).header)
    }

    @Test
    fun 뜻이가까운자료가있는0건일때_디코드하면_최근저장대신그자료를보이는지() {
        // given & when
        val result = entries(
            """{"kind":"noResults","query":{"text":"쿠버","words":"쿠버","tags":[]},"recent":[$item],"related":[$item,$item]}""",
        )

        // then
        val texts = result.filterIsInstance<TextLine>().map { it.emphasis }
        assertEquals(listOf("0건: \"쿠버\"", "뜻이 가까운 자료 2건 (낱말은 다름)"), texts)
        assertEquals(2, (result.last() as TerminalEntryUi.ItemList).items.size)
    }

    @Test
    fun 시점이붙은0건일때_디코드하면_시점을뺀검색어와기간없이칩을쓰는지() {
        // given & when
        val result = entries(
            """{"kind":"noResults","query":{"text":"결제 #위젯 지난달","words":"결제","tags":["위젯"]},"recent":[],"period":$lastMonth}""",
        )

        // then
        assertEquals("0건: \"결제 #위젯\" (지난달)", (result[0] as TextLine).emphasis)
        val chip = result[1] as ChipLine
        assertEquals("→ 기간 없이: ", chip.prefix)
        assertEquals("찾기 결제 #위젯", chip.chips.single().command)
    }

    @Test
    fun 고치기편집칸이열려있을때_디코드하면_번호와제목과요약을옮기고닫히면null인지() {
        // given & when
        val open = decodeTerminalState("""{"limits":$limits,"lines":[],"revising":{"number":131,"title":"웹훅","summary":"요약"}}""")
        val closed = decodeTerminalState("""{"limits":$limits,"lines":[],"revising":null}""")

        // then
        assertEquals(TerminalReviseUi(131, "웹훅", "요약"), open.revising)
        assertNull(closed.revising)
    }
}
