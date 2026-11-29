package com.unwrap.grep.feature.terminal.adapter

import com.unwrap.grep.feature.terminal.ui.TerminalOriginalPreview
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class TerminalOriginalPreviewTest {
    @Test
    fun 이미지파일일때_미리보기를정하면_미리보기주소로그림을그리는지() {
        // given & when
        val preview = originalPreview(previewUrl = "https://f/3.png", source = "png", originalUrl = "https://f/3")

        // then
        assertEquals(TerminalOriginalPreview.Image("https://f/3.png"), preview)
    }

    @Test
    fun PDF파일일때_미리보기를정하면_원본주소로첫쪽을그리는지() {
        // given & when
        val preview = originalPreview(previewUrl = null, source = "PDF", originalUrl = "https://f/3.pdf")

        // then
        assertEquals(TerminalOriginalPreview.PdfFirstPage("https://f/3.pdf"), preview)
    }

    @Test
    fun 링크나글이거나원본주소가없을때_미리보기를정하면_없는지() {
        // given & when & then
        assertNull(originalPreview(previewUrl = null, source = "example.com", originalUrl = null))
        assertNull(originalPreview(previewUrl = null, source = "pdf", originalUrl = null))
        assertNull(originalPreview(previewUrl = null, source = null, originalUrl = "https://f/3.docx"))
    }
}
