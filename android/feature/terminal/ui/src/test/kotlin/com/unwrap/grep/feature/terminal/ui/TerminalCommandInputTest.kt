package com.unwrap.grep.feature.terminal.ui

import androidx.compose.ui.text.TextRange
import androidx.compose.ui.text.input.TextFieldValue
import org.junit.Assert.assertEquals
import org.junit.Assert.assertSame
import org.junit.Test

class TerminalCommandInputTest {
    @Test
    fun 빈입력줄일때_칩이글을채우면_커서가글끝에놓이는지() {
        // given
        val shown = TextFieldValue("", TextRange(0))

        // when
        val next = commandInputValue(shown, "찾기 ")

        // then
        assertEquals("찾기 ", next.text)
        assertEquals(TextRange(3), next.selection)
    }

    @Test
    fun 글이남아있을때_바깥에서다른글로바꾸면_커서가새글끝에놓이는지() {
        // given
        val shown = TextFieldValue("결제", TextRange(1))

        // when
        val next = commandInputValue(shown, "고르기 ")

        // then
        assertEquals("고르기 ", next.text)
        assertEquals(TextRange(4), next.selection)
    }

    @Test
    fun 커서를글가운데로옮겼을때_글이그대로면_커서를그대로두는지() {
        // given
        val shown = TextFieldValue("찾기 결제", TextRange(2))

        // when
        val next = commandInputValue(shown, "찾기 결제")

        // then
        assertSame(shown, next)
    }
}
