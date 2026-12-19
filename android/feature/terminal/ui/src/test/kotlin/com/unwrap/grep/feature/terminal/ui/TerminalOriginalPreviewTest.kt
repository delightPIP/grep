package com.unwrap.grep.feature.terminal.ui

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class TerminalOriginalPreviewTest {
    @Test
    fun 보통크기그림일때_줄임배수를정하면_폭1080이상으로만줄이는지() {
        // given & when & then
        assertEquals(1, previewSampleSize(width = 1080, height = 1920))
        assertEquals(2, previewSampleSize(width = 4032, height = 3024))
    }

    @Test
    fun 세로로아주긴그림일때_줄임배수를정하면_그릴수있는픽셀수까지줄이는지() {
        // given: 폭 1500px, 높이 17,000px(ARGB 약 100MB)
        val width = 1500
        val height = 17_000

        // when
        val sample = previewSampleSize(width, height)

        // then
        assertTrue((width / sample).toLong() * (height / sample) <= PREVIEW_MAX_PIXELS)
    }
}
