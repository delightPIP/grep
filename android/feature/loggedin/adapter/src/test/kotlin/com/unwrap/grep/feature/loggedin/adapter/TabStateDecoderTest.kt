package com.unwrap.grep.feature.loggedin.adapter

import com.unwrap.grep.feature.loggedin.ui.ArchiveAutoGroupEntry
import com.unwrap.grep.feature.loggedin.ui.ArchiveFilterValue
import com.unwrap.grep.feature.loggedin.ui.ArchiveNamedCount
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class TabStateDecoderTest {
    @Test
    fun 처음열기전null일때_디코드하면_보관함과설정모두null인지() {
        // given & when & then
        assertNull(decodeArchiveState("null"))
        assertNull(decodeSettingsState("null"))
        assertNull(decodeArchiveState("깨진 JSON"))
    }

    @Test
    fun 보관함상태JSON일때_디코드하면_구역과거르기와상태를읽는지() {
        // given
        val json = """
            {"groups":[{"group":"date","value":"week","count":4}],
             "bundles":[{"name":"발표","count":0}],
             "savedSearches":[{"query":"결제","count":2}],
             "filter":{"kind":"auto","group":"date","value":"week"},
             "items":[],"hasMore":true,"status":"loading"}
        """.trimIndent()

        // when
        val state = requireNotNull(decodeArchiveState(json))

        // then
        assertEquals(listOf(ArchiveAutoGroupEntry("date", "week", 4)), state.sections.groups)
        assertEquals(listOf(ArchiveNamedCount("발표", 0)), state.sections.bundles)
        assertEquals(listOf(ArchiveNamedCount("결제", 2)), state.sections.savedSearches)
        assertEquals(ArchiveFilterValue.Auto("date", "week"), state.sections.filter)
        assertTrue(state.hasMore)
        assertEquals(ArchiveLoadStatus.LOADING, state.status)
    }

    @Test
    fun 날짜가걸린보관함상태일때_디코드하면_날짜를읽고없으면null인지() {
        // given
        val withPeriod = """{"filter":{"kind":"auto","group":"format","value":"image"},"period":"지난주","items":[],"status":"idle"}"""
        val withoutPeriod = """{"filter":{"kind":"all"},"period":null,"items":[],"status":"idle"}"""

        // when
        val period = decodeArchiveState(withPeriod)?.sections?.period
        val none = decodeArchiveState(withoutPeriod)?.sections?.period

        // then
        assertEquals("지난주", period)
        assertEquals(null, none)
    }

    @Test
    fun 이미지자료일때_행을디코드하면_미리보기주소를읽고없으면null인지() {
        // given
        val image = JSONObject("""{"number":3,"kind":"image","title":"a.png","status":"ready","savedAt":"","previewUrl":"https://s/a.png?sig"}""")
        val link = JSONObject("""{"number":4,"kind":"link","title":"a","status":"ready","savedAt":"","previewUrl":null}""")

        // when
        val imageRow = decodeArchiveRow(image)
        val linkRow = decodeArchiveRow(link)

        // then
        assertEquals("https://s/a.png?sig", imageRow.previewUrl)
        assertEquals(null, linkRow.previewUrl)
    }

    @Test
    fun 처리끝난링크자료일때_행을디코드하면_출처와한국시각과태그3개를쓰는지() {
        // given
        val json = """
            {"items":[{"number":131,"kind":"link","title":"결제 가이드","source":"tosspayments","status":"ready",
              "listSummary":"결제 흐름","partialNote":"앞 5쪽만","tags":["결제","sdk","가이드","웹"],
              "savedAt":"2026-11-26T05:03:00Z"}],"hasMore":false,"status":"idle","filter":{"kind":"all"}}
        """.trimIndent()

        // when
        val row = requireNotNull(decodeArchiveState(json)).rows.single()

        // then
        assertEquals("결제 가이드", row.title)
        assertEquals("tosspayments · 2026-11-26 14:03", row.meta)
        assertEquals("결제 흐름 (앞 5쪽만)", row.summary)
        assertFalse(row.summaryIsWarning)
        assertEquals(listOf("결제", "sdk", "가이드"), row.tags)
    }

    @Test
    fun 글자료와막힌자료일때_행을디코드하면_첫줄24자제목과경고요약인지() {
        // given
        val json = """
            {"items":[
              {"number":5,"kind":"text","title":"가나다라마바사아자차카타파하가나다라마바사아자차카타\n둘째 줄","source":null,
               "status":"processing","tags":[],"savedAt":"2026-11-26T05:03:00Z"},
              {"number":6,"kind":"link","title":"스레드","source":"threads.net","status":"blocked","tags":[],
               "savedAt":"2026-11-26T05:03:00Z"}],"hasMore":false,"status":"idle"}
        """.trimIndent()

        // when
        val rows = requireNotNull(decodeArchiveState(json)).rows

        // then
        assertEquals("가나다라마바사아자차카타파하가나다라마바사아자차", rows[0].title)
        assertEquals("2026-11-26 14:03", rows[0].meta)
        assertEquals("· 요약 생성 중", rows[0].summary)
        assertEquals("! 본문 못 가져옴 → 고치기 6", rows[1].summary)
        assertTrue(rows[1].summaryIsWarning)
    }

    @Test
    fun 글자료제목24번째에이모지가걸릴때_행을디코드하면_이모지를반쪽내지않는지() {
        // given: 23자 뒤 24번째가 이모지(서로게이트 쌍)
        val head = "가".repeat(23)
        val json = """
            {"items":[{"number":5,"kind":"text","title":"$head😀끝","source":null,
              "status":"processing","tags":[],"savedAt":"2026-11-26T05:03:00Z"}],"hasMore":false,"status":"idle"}
        """.trimIndent()

        // when
        val rows = requireNotNull(decodeArchiveState(json)).rows

        // then: core `ItemRowText.textTitle`처럼 글자 단위로 24개
        assertEquals("$head😀", rows[0].title)
    }

    @Test
    fun 설정상태JSON일때_디코드하면_계정과연결을읽고계정이없으면null인지() {
        // given
        val json = """
            {"account":{"authProvider":"google","itemCount":3},
             "connections":[{"number":1,"client":"Claude","connectedAt":"2026-11-19T16:00:00Z","lastReadAt":null}]}
        """.trimIndent()

        // when
        val state = requireNotNull(decodeSettingsState(json))
        val noAccount = requireNotNull(decodeSettingsState("""{"account":null,"connections":[]}"""))

        // then
        assertEquals(SettingsAccountValue("google", 3), state.account)
        assertEquals("Claude", state.connections.single().client)
        assertNull(state.connections.single().lastReadAt)
        assertNull(noAccount.account)
    }

    @Test
    fun 보관함자료일때_고른것낱말을만들면_터미널선택줄과같은규칙인지() {
        // given & when & then
        assertEquals("tosspayments 131", archivePickTag(131, "link", "tosspayments", "결제"))
        assertEquals("글 5", archivePickTag(5, "text", null, "메모"))
        assertEquals("PDF 9", archivePickTag(9, "file", null, "a.pdf"))
    }
}
