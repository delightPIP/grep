package com.unwrap.grep.feature.loggedin.ui

import org.junit.Assert.assertEquals
import org.junit.Test

class ArchiveSectionsTest {
    private val sections = ArchiveSections(
        groups = listOf(
            ArchiveAutoGroupEntry("tag", "결제", 9),
            ArchiveAutoGroupEntry("date", "week", 6),
            ArchiveAutoGroupEntry("format", "link", 18),
            ArchiveAutoGroupEntry("source", "direct", 3),
            ArchiveAutoGroupEntry("format", "file", 0),
        ),
        bundles = listOf(ArchiveNamedCount("발표", 3), ArchiveNamedCount("빈 묶음", 0)),
        savedSearches = listOf(ArchiveNamedCount("결제", 5), ArchiveNamedCount("쿠버", 0)),
    )

    @Test
    fun 구역값이있을때_무리를만들면_전체묶음저장한찾기형식출처날짜태그차례인지() {
        // given & when
        val groups = archiveSectionGroups(sections)

        // then
        assertEquals(listOf(null, "묶음", "저장한 찾기", "형식", "출처", "날짜", "태그 (AI 추정)"), groups.map { it.title })
    }

    @Test
    fun 건수가0일때_무리를만들면_묶음은남기고저장한찾기와자동묶음은빼는지() {
        // given & when
        val groups = archiveSectionGroups(sections).associateBy { it.title }

        // then
        assertEquals(listOf("발표", "빈 묶음"), groups.getValue("묶음").entries.map { it.label })
        assertEquals(listOf("결제"), groups.getValue("저장한 찾기").entries.map { it.label })
        assertEquals(listOf("링크"), groups.getValue("형식").entries.map { it.label })
    }

    @Test
    fun 자동묶음값일때_낱말을만들면_정책낱말과직접넣음과태그표시를쓰는지() {
        // given & when & then
        assertEquals("이미지", autoGroupLabel("format", "image"))
        assertEquals("이번 주", autoGroupLabel("date", "week"))
        assertEquals("직접 넣음", autoGroupLabel("source", "direct"))
        assertEquals("a.com", autoGroupLabel("source", "a.com"))
        assertEquals("#결제", autoGroupLabel("tag", "결제"))
    }

    @Test
    fun 거르기마다_목록머리를만들면_웹과같은이름인지() {
        // given & when & then
        assertEquals("전체", archiveFilterTitle(ArchiveFilterValue.All))
        assertEquals("날짜 · 이번 주", archiveFilterTitle(ArchiveFilterValue.Auto("date", "week")))
        assertEquals("태그 (AI 추정) · #결제", archiveFilterTitle(ArchiveFilterValue.Auto("tag", "결제")))
        assertEquals("묶음 발표", archiveFilterTitle(ArchiveFilterValue.Bundle("발표")))
        assertEquals("찾기 결제", archiveFilterTitle(ArchiveFilterValue.SavedSearch("결제")))
    }

    @Test
    fun 구역을누를때_칸의거르기를보면_묶음과저장한찾기와자동묶음값을그대로쓰는지() {
        // given & when
        val filters = archiveSectionGroups(sections).flatMap { it.entries }.map { it.filter }

        // then
        assertEquals(ArchiveFilterValue.All, filters.first())
        assertEquals(true, ArchiveFilterValue.Bundle("빈 묶음") in filters)
        assertEquals(true, ArchiveFilterValue.SavedSearch("결제") in filters)
        assertEquals(true, ArchiveFilterValue.Auto("tag", "결제") in filters)
    }
}
