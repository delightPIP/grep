package com.unwrap.grep.feature.share.adapter

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class ShareIntentTextTest {
    @Test
    fun 주소만이거나제목과주소일때_공유글을나누면_링크인지() {
        // given & when & then
        assertEquals(ShareItem.Link("https://a.com/x"), shareItemFromText("https://a.com/x"))
        assertEquals(ShareItem.Link("https://a.com/x"), shareItemFromText("결제 가이드\nhttps://a.com/x", subject = "결제 가이드"))
        assertEquals(ShareItem.Link("https://a.com/x"), shareItemFromText("이거 봐 https://a.com/x."))
    }

    @Test
    fun 주소끝에괄호가있을때_공유글을나누면_짝이있는괄호는남기고짝없는괄호만떼는지() {
        // given & when & then
        assertEquals(
            ShareItem.Link("https://en.wikipedia.org/wiki/Mercury_(planet)"),
            shareItemFromText("https://en.wikipedia.org/wiki/Mercury_(planet)"),
        )
        assertEquals(ShareItem.Link("https://a.com/x"), shareItemFromText("링크(https://a.com/x)"))
        assertEquals(ShareItem.Link("https://a.com/[1]"), shareItemFromText("[https://a.com/[1]]."))
    }

    @Test
    fun 주소가없거나글이길때_공유글을나누면_글인지() {
        // given
        val long = "회의 메모 ".repeat(20) + "https://a.com"

        // when & then
        assertEquals(ShareItem.Text("메모 한 줄"), shareItemFromText("  메모 한 줄 "))
        assertTrue(shareItemFromText(long) is ShareItem.Text)
        assertNull(shareItemFromText("   "))
        assertNull(shareItemFromText(null))
    }

    @Test
    fun 받은것마다_이름과본문여부를보면_링크만본문이없는지() {
        // given
        val link = ShareItem.Link("https://a.com")
        val file = ShareItem.File("/c/share/1-a.pdf", "a.pdf", 10)

        // when & then
        assertEquals("https://a.com", shareItemLabel(link))
        assertEquals("a.pdf", shareItemLabel(file))
        assertFalse(shareItemCarriesBody(link))
        assertTrue(shareItemCarriesBody(file))
        assertTrue(shareItemCarriesBody(ShareItem.Text("메모")))
    }

    @Test
    fun 파일크기가20MB를넘을때_받기전에보면_너무크다고하는지() {
        // given
        val limit = 20L * 1024 * 1024

        // when & then: COM-004 비고, 20MB는 20 × 1024 × 1024 바이트
        assertFalse(shareFileTooLarge(limit))
        assertTrue(shareFileTooLarge(limit + 1))
        assertFalse(shareFileTooLarge(null))
    }
}
