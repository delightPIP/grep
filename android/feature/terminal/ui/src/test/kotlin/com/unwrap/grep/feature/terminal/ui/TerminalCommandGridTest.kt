package com.unwrap.grep.feature.terminal.ui

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class TerminalCommandGridTest {
    @Test
    fun 명령격자를열었을때_칸을보면_도움말표와같은18개명령이같은차례인지() {
        // given
        val guideOrder = TerminalFormat.guideRows.map { it.korean }
        val expected = listOf(
            "담기", "최근", "찾기", "열기", "찾아두기", "고르기", "넘기기", "묶음", "고치기",
            "버리기", "되살리기", "휴지통", "휴지통 비우기", "가져오기", "연결", "로그아웃", "도움말", "설명",
        )

        // when
        val labels = CommandGridCells.map { it.label.removeSuffix(" _") }

        // then
        assertEquals(expected, labels)
        assertTrue(guideOrder.all { it in labels })
    }

    @Test
    fun 인자가필요한명령칸일때_누르면_입력줄에넣고밑줄표시가붙는지() {
        // given & when
        val staged = CommandGridCells.filterNot { it.submitsImmediately }

        // then
        assertTrue(staged.all { it.label.endsWith(" _") && it.command.endsWith(" ") })
        assertFalse(staged.any { it.command == "최근" })
    }

    @Test
    fun 인자없는명령칸일때_누르면_바로실행하는지() {
        // given & when
        val immediate = CommandGridCells.filter { it.submitsImmediately }.map { it.command }

        // then
        assertEquals(listOf("최근", "넘기기", "휴지통", "휴지통 비우기", "가져오기", "연결", "로그아웃", "도움말"), immediate)
    }
}
