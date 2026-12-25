package com.unwrap.grep.feature.loggedin.ui

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/** 보관함 머리줄의 `이 찾기 저장`·`저장한 찾기`·`지우기`(U5-B-02, ARC-012 규칙 10·11). */
class ArchiveSavedSearchTest {
    private fun shownSearch(query: String, saved: List<ArchiveNamedCount>) =
        ArchiveSections(savedSearches = saved, filter = ArchiveFilterValue.SavedSearch(query))

    @Test
    fun 저장하지않은검색어일때_찾기칸으로찾으면_이찾기저장을두고찾아두기를실행하는지() {
        // given: 낱말 차례가 다르면 다른 검색어다(규칙 2)
        val sections = shownSearch(QUERY, saved = listOf(ArchiveNamedCount("캠페인 텀블러", 4)))

        // when
        val control = savedSearchControl(sections, typedQuery = QUERY)

        // then
        assertEquals(SavedSearchControl.Save("찾아두기 텀블러 캠페인"), control)
    }

    @Test
    fun 이미저장한검색어일때_공백만다르게찾기칸으로찾으면_건수와저장한찾기라고만쓰는지() {
        // given
        val typed = "텀블러   캠페인"
        val sections = shownSearch(typed, saved = listOf(ArchiveNamedCount(QUERY, 4)))

        // when
        val control = savedSearchControl(sections, typedQuery = typed)

        // then
        assertEquals(SavedSearchControl.Saved, control)
        assertEquals(4, knownArchiveCount(sections))
    }

    @Test
    fun 저장한찾기가0건일때_찾기칸으로찾으면_저장한찾기라고만쓰는지() {
        // given: 0건이라 구역에 없는 것도 저장된 것이다(규칙 12)
        val sections = shownSearch(QUERY, saved = listOf(ArchiveNamedCount(QUERY, 0)))

        // when
        val control = savedSearchControl(sections, typedQuery = QUERY)

        // then
        assertEquals(SavedSearchControl.Saved, control)
    }

    @Test
    fun 저장한찾기가있을때_구역에서그것을열면_지우기를두고지우기명령을실행하는지() {
        // given: 확인(규칙 7)은 터미널이 받는다
        val sections = shownSearch(QUERY, saved = listOf(ArchiveNamedCount(QUERY, 4)))

        // when
        val control = savedSearchControl(sections, typedQuery = null)

        // then
        assertEquals(SavedSearchControl.Delete("찾아두기 텀블러 캠페인 지우기"), control)
    }

    @Test
    fun 구역에서저장한찾기를열었을때_그찾기가지워지면_이찾기저장으로바뀌는지() {
        // given
        val opened = shownSearch(QUERY, saved = listOf(ArchiveNamedCount(QUERY, 4)))

        // when
        val control = savedSearchControl(opened.copy(savedSearches = emptyList()), typedQuery = null)

        // then
        assertEquals(SavedSearchControl.Save("찾아두기 텀블러 캠페인"), control)
    }

    @Test
    fun 찾기가아닌조건일때_머리줄을만들면_저장한찾기칸을두지않는지() {
        // given
        val filters = listOf(
            ArchiveFilterValue.All,
            ArchiveFilterValue.Bundle(QUERY),
            ArchiveFilterValue.Auto("format", "image"),
        )
        val saved = listOf(ArchiveNamedCount(QUERY, 4))

        // when
        val controls = filters.map { savedSearchControl(ArchiveSections(savedSearches = saved, filter = it), typedQuery = QUERY) }

        // then
        controls.forEach { assertNull(it) }
    }

    private companion object {
        const val QUERY = "텀블러 캠페인"
    }
}
