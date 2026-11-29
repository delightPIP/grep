package com.unwrap.grep.feature.loggedin.ui

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.LocalDate

class ArchivePeriodTest {
    @Test
    fun 십일월일때_날짜낱말을만들면_터미널시점과같고그앞두달은월인지() {
        // given
        val today = LocalDate.of(2026, 11, 29)

        // when
        val choices = archivePeriodChoices(today)

        // then
        assertEquals(listOf("오늘", "어제", "이번주", "지난주", "이번달", "지난달", "9월", "8월"), choices)
    }

    @Test
    fun 일월일때_날짜낱말을만들면_작년달로넘어가는지() {
        // given
        val today = LocalDate.of(2027, 1, 5)

        // when
        val choices = archivePeriodChoices(today)

        // then
        assertEquals(listOf("11월", "10월"), choices.takeLast(2))
    }

    @Test
    fun 날짜가걸렸을때_머리이름을만들면_전체는날짜만다른조건은뒤에붙이는지() {
        // given & when & then
        assertEquals("지난주", archiveTitle(ArchiveFilterValue.All, "지난주"))
        assertEquals("형식 · 이미지 · 지난주", archiveTitle(ArchiveFilterValue.Auto("format", "image"), "지난주"))
        assertEquals("형식 · 이미지", archiveTitle(ArchiveFilterValue.Auto("format", "image"), null))
    }

    @Test
    fun 조건마다_날짜를더할수있는지보면_전체와형식출처태그만인지() {
        // given & when & then
        assertTrue(canAddArchivePeriod(ArchiveFilterValue.All))
        assertTrue(canAddArchivePeriod(ArchiveFilterValue.Auto("source", "a.com")))
        assertFalse(canAddArchivePeriod(ArchiveFilterValue.Auto("date", "week")))
        assertFalse(canAddArchivePeriod(ArchiveFilterValue.Bundle("발표")))
        assertFalse(canAddArchivePeriod(ArchiveFilterValue.SavedSearch("결제")))
    }

    @Test
    fun 조건과날짜가없을때만_첫화면인지() {
        // given & when & then
        assertTrue(isArchiveHome(ArchiveSections()))
        assertFalse(isArchiveHome(ArchiveSections(period = "오늘")))
        assertFalse(isArchiveHome(ArchiveSections(filter = ArchiveFilterValue.Bundle("발표"))))
    }

    @Test
    fun 들어간화면일때_건수를보면_묶음건수로알고날짜가겹치면모르는지() {
        // given
        val sections = ArchiveSections(
            groups = listOf(ArchiveAutoGroupEntry("format", "image", 13)),
            bundles = listOf(ArchiveNamedCount("발표", 3)),
        )

        // when & then
        assertEquals(13, knownArchiveCount(sections.copy(filter = ArchiveFilterValue.Auto("format", "image"))))
        assertEquals(3, knownArchiveCount(sections.copy(filter = ArchiveFilterValue.Bundle("발표"))))
        assertNull(knownArchiveCount(sections.copy(filter = ArchiveFilterValue.Auto("format", "image"), period = "오늘")))
        assertNull(knownArchiveCount(sections))
    }

    @Test
    fun 형식이미지일때만_격자로그리는지() {
        // given & when & then
        assertTrue(isArchiveImageGrid(ArchiveFilterValue.Auto("format", "image")))
        assertFalse(isArchiveImageGrid(ArchiveFilterValue.Auto("format", "file")))
        assertFalse(isArchiveImageGrid(ArchiveFilterValue.All))
    }
}
