package com.unwrap.grep.feature.terminal.ui

import org.junit.Assert.assertEquals
import org.junit.Test

class TerminalSpokenLabelTest {
    @Test
    fun 뒤를이어치는칩일때_읽을이름을만들면_밑줄없이명령만인지() {
        // given
        val labels = listOf("찾기 _", "고르기 _", "최근", " 묶음 _ ")

        // when
        val spoken = labels.map(::spokenChipLabel)

        // then
        assertEquals(listOf("찾기", "고르기", "최근", "묶음"), spoken)
    }
}
