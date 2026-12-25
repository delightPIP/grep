package com.unwrap.grep.feature.terminal.adapter

import com.unwrap.grep.feature.terminal.ui.TerminalEntryUi
import com.unwrap.grep.feature.terminal.ui.TerminalEntryUi.ChipLine
import com.unwrap.grep.feature.terminal.ui.TerminalEntryUi.TextLine
import com.unwrap.grep.feature.terminal.ui.TerminalTone
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class TerminalFeatureLineDecoderTest {
    /** 코어 `TerminalLimits.current`와 같은 값. */
    private val limits = TerminalLimits(handoffInstant = 5, handoffFirstPage = 10, importMax = 200, uploadMaxMegabytes = 20)

    private val item = """
        {"number":7,"kind":"link","title":"결제 가이드","source":"a.com","status":"ready",
         "listSummary":"고친 요약","summarySource":"user","tags":["결제"],"savedAt":"2026-11-26T05:03:00Z"}
    """.trimIndent()

    private fun entries(lineJson: String, picked: Set<Int> = emptySet()): List<TerminalEntryUi> {
        val decoded = decodeFeatureLine(JSONObject(lineJson), picked, limits)
        return requireNotNull(decoded) { "그리지 않은 줄: $lineJson" }
    }

    private fun texts(list: List<TerminalEntryUi>) = list.filterIsInstance<TextLine>().map { it.emphasis }

    @Test
    fun 인코더가내보내는피처줄종류일때_디코드하면_모두그려지는지() {
        // given
        val kinds = listOf(
            "dropConfirm", "dropped", "revived", "binList", "binEmptyConfirm", "binEmptied", "revised", "tagsRemoved",
            "samplesSaved", "unpicked", "pickCleared", "signOutEverywhereConfirm", "bundleList", "bundleAdded",
            "bundleView", "bundleNotFound", "bundleUnpicked", "notInBundle", "bundleDeleteConfirm", "bundleDeleted",
            "bundleNameInvalid", "folderHint", "itemDetail", "oneNumberOnly", "searchSaved", "savedSearchList",
            "savedSearchPeriod", "savedSearchTooLong", "savedSearchDeleteConfirm", "savedSearchDeleted",
            "savedSearchNotFound", "connectionList", "disconnectConfirm", "disconnected", "connectionNotFound",
            "connectionEnded", "importPrompt", "importProgress", "importFinished", "importSuggest",
        )

        // when
        val missing = kinds.filter { decodeFeatureLine(JSONObject("""{"kind":"$it"}"""), emptySet(), limits) == null }

        // then
        assertEquals(40, kinds.size)
        assertEquals(emptyList<String>(), missing)
    }

    @Test
    fun 가져오기를쳤을때_디코드하면_앱은웹데스크톱안내한줄이고칩이없는지() {
        // given & when
        val result = entries("""{"kind":"importPrompt"}""")

        // then
        assertEquals(listOf("가져오기는 웹·데스크톱에서 (북마크 파일을 끌어다 놓기)"), texts(result))
        assertEquals(1, result.size)
    }

    @Test
    fun 여러건버리기확인줄일때_디코드하면_경고와실행낱말칩이나오는지() {
        // given & when
        val result = entries("""{"kind":"dropConfirm","total":3}""")

        // then
        assertEquals(listOf("버리기? 3건 (휴지통으로)"), texts(result))
        val chipLine = result[1] as ChipLine
        assertEquals("→ 실행: ", chipLine.prefix)
        assertEquals(listOf("버리기"), chipLine.chips.map { it.command })
        assertTrue(chipLine.chips.single().submitsImmediately)
        assertEquals(" 다시 입력 · 취소: 그 외 입력", chipLine.suffix)
    }

    @Test
    fun 버린줄일때_디코드하면_되살리기번호를모두적는지() {
        // given & when
        val result = entries("""{"kind":"dropped","items":[{"number":3,"title":"a"},{"number":9,"title":"b"}]}""")

        // then
        assertEquals(listOf("휴지통 2건 (30일 뒤 삭제, 되살리기 3 9)"), texts(result))
    }

    @Test
    fun 휴지통목록일때_디코드하면_남은날을메타에쓰고비어있으면안내만하는지() {
        // given
        val list = """{"kind":"binList","total":3,"hasMore":true,"items":[{"item":$item,"trashedAt":"2026-11-26T05:03:00Z","daysLeft":29}]}"""

        // when
        val result = entries(list)
        val empty = entries("""{"kind":"binList","total":0,"items":[],"hasMore":false}""")

        // then
        val itemList = result[0] as TerminalEntryUi.ItemList
        assertEquals("3건 중 1건", itemList.header)
        assertEquals("a.com · 29일 남음", itemList.items.single().meta)
        assertNull(itemList.items.single().summary)
        assertTrue(itemList.hasMore)
        val footer = result[1] as ChipLine
        assertEquals(listOf("되살리기 ", "휴지통 비우기"), footer.chips.map { it.command })
        assertFalse(footer.chips[0].submitsImmediately)
        assertEquals(listOf("휴지통 비어 있음"), texts(empty))
    }

    @Test
    fun 직접고친요약이있을때_고침줄을디코드하면_요약줄을흐리게덧붙이는지() {
        // given & when
        val result = entries("""{"kind":"revised","item":$item}""")

        // then
        assertEquals(listOf("고침  7번 결제 가이드"), texts(result))
        val plain = result[1] as TerminalEntryUi.PlainLine
        assertEquals("요약 (직접 고침)  고친 요약", plain.text)
        assertTrue(plain.dim)
    }

    @Test
    fun 자료에없는태그를지우라고쳤을때_디코드하면_오류로번호와없는태그를적는지() {
        // given & when: commands 6절(#489)
        val result = entries("""{"kind":"tagsNotFound","number":7,"tags":["할인","음료"]}""")

        // then
        assertEquals(listOf("7번에 없는 태그: #할인 #음료"), texts(result))
        assertEquals(TerminalTone.ERROR, (result.single() as TextLine).tone)
    }

    @Test
    fun 모든기기로그아웃확인일때_연결수에따라_0개포함연결칸을넣고모르면빼는지() {
        // given & when: U4-B-10
        val withConnections = entries("""{"kind":"signOutEverywhereConfirm","connectionCount":2}""")
        val zeroConnections = entries("""{"kind":"signOutEverywhereConfirm","connectionCount":0}""")
        val unknown = entries("""{"kind":"signOutEverywhereConfirm","connectionCount":null}""")

        // then
        assertEquals("로그아웃? 모든 기기 · AI 도구 연결 2개 (다른 기기는 최대 1시간 뒤)", texts(withConnections).single())
        assertEquals("로그아웃? 모든 기기 · AI 도구 연결 0개 (다른 기기는 최대 1시간 뒤)", texts(zeroConnections).single())
        assertEquals("로그아웃? 모든 기기 (다른 기기는 최대 1시간 뒤)", texts(unknown).single())
    }

    @Test
    fun 묶음목록일때_디코드하면_이름칩과건수를쓰고없으면할일을안내하는지() {
        // given & when
        val list = entries("""{"kind":"bundleList","bundles":[{"name":"발표","count":3}]}""")
        val empty = entries("""{"kind":"bundleList","bundles":[]}""")

        // then
        assertEquals("1개 묶음", (list[0] as TerminalEntryUi.PlainLine).text)
        val row = list[1] as ChipLine
        assertEquals("묶음 발표", row.chips.single().command)
        assertEquals("발표", row.chips.single().label)
        assertEquals("  3건", row.suffix)
        assertEquals(listOf("묶음 0개"), texts(empty))
        assertEquals(listOf("고르기 ", "묶음 "), empty.filterIsInstance<ChipLine>().map { it.chips.single().command })
    }

    @Test
    fun 묶음보기일때_디코드하면_머리줄에이름과건수를쓰는지() {
        // given & when
        val result = entries("""{"kind":"bundleView","name":"발표","total":5,"hasMore":true,"items":[$item]}""", setOf(7))

        // then
        val list = result.single() as TerminalEntryUi.ItemList
        assertEquals("묶음 발표  5건 중 1건", list.header)
        assertTrue(list.items.single().isPicked)
    }

    @Test
    fun 자세히보기일때_디코드하면_출처링크와요약이름표와태그묶음칩과동작칩이나오는지() {
        // given
        val detail = """
            {"kind":"itemDetail","detail":{"item":$item,"url":"https://a.com/x","handoffSummary":"넘길 요약",
             "allTags":["결제"],"bundles":[],"bodyLength":1234,"body":"본문","bodyFromImage":true,
             "originalUrl":null,"previewUrl":null}}
        """.trimIndent()

        // when
        val entry = entries(detail).single() as TerminalEntryUi.ItemDetail

        // then
        val rows = entry.rows.associateBy { it.label }
        assertEquals("a.com", rows.getValue("출처").value)
        assertEquals("https://a.com/x", rows.getValue("출처").linkUrl)
        assertEquals("2026-11-26 14:03", rows.getValue("저장").value)
        assertEquals("넘길 요약", rows.getValue("요약 (직접 고침)").value)
        assertEquals(listOf("찾기 #결제"), rows.getValue("태그 (AI 추정)").chips.map { it.command })
        assertEquals("없음", rows.getValue("묶음").value)
        assertEquals("(이미지에서 읽음) 1,234자", entry.bodyHead)
        assertFalse(entry.bodyExpandedInitially)
        assertEquals(listOf("고르기 7", "묶음 ", "고치기 7", "버리기 7"), entry.actions.map { it.command })
    }

    @Test
    fun 번호를받는명령을번호없이쳤을때_디코드하면_번호없음과예시가나오는지() {
        // given: ARC-001 사용자 문구 `번호 없음  예: <명령> 131`
        val cases = listOf(
            "drop" to "번호 없음  예: 버리기 131",
            "revive" to "번호 없음  예: 되살리기 131",
            "revise" to "번호 없음  예: 고치기 131",
            "pack" to "번호 없음  예: 묶음 <이름> 빼기 131",
        )

        val lines = cases.joinToString(",") { (command, _) -> """{"kind":"missingArgument","command":"$command"}""" }

        // when
        val state = decodeTerminalState("""{"limits":{"handoffInstant":5,"handoffFirstPage":10,"importMax":200,"uploadMaxMegabytes":20},"lines":[$lines]}""")

        // then
        val shown = state.blocks.single().entries.map { it as TextLine }
        assertEquals(cases.map { it.second }, shown.map { it.emphasis })
        assertEquals(listOf(TerminalTone.ERROR), shown.map { it.tone }.distinct())
    }

    @Test
    fun 넘기기와연결끊기와설명에받을것이없을때_디코드하면_빠진것과예시가나오는지() {
        // given: commands 6절 "빠진 인자"
        val cases = listOf(
            "handoff" to "선택한 자료 없음  예: 고르기 131",
            "plug" to "번호 없음  예: 연결 끊기 1",
            "about" to "명령 없음  예: 설명 찾기",
        )
        val lines = cases.joinToString(",") { (command, _) -> """{"kind":"missingArgument","command":"$command"}""" }

        // when
        val state = decodeTerminalState("""{"limits":{"handoffInstant":5,"handoffFirstPage":10,"importMax":200,"uploadMaxMegabytes":20},"lines":[$lines]}""")

        // then
        val shown = state.blocks.single().entries.map { it as TextLine }
        assertEquals(cases.map { it.second }, shown.map { it.emphasis })
        assertEquals(listOf(TerminalTone.ERROR), shown.map { it.tone }.distinct())
    }

    @Test
    fun 시점만붙여찾았을때_디코드하면_검색어없음뒤에최근명령칩이나오는지() {
        // given: 시점만으로는 찾지 않고 `최근 <시점>`으로 안내한다(commands 3절)
        val line = """{"kind":"missingArgument","command":"seek","sub":null,"suggestion":"최근 오늘"}"""

        // when
        val state = decodeTerminalState("""{"limits":{"handoffInstant":5,"handoffFirstPage":10,"importMax":200,"uploadMaxMegabytes":20},"lines":[$line]}""")

        // then
        val entries = state.blocks.single().entries
        assertEquals("검색어 없음  예: 찾기 결제", (entries[0] as TextLine).emphasis)
        val hint = entries[1] as TerminalEntryUi.ChipLine
        assertEquals("→ ", hint.prefix)
        assertEquals(listOf("최근 오늘"), hint.chips.map { it.command })
    }

    @Test
    fun 본문못가져온링크자료일때_자세히보기를디코드하면_이유마다상태문구가나오는지() {
        // given: 이유 값은 서버 낱말 그대로 온다(`login_required` 등)
        val reasons = listOf(
            "login_required" to "로그인 필요",
            "access_denied" to "접근 거부",
            "disallowed_url" to "열지 않는 주소",
            "no_text" to "글자 없음",
        )

        reasons.forEach { (reason, label) ->
            val blocked = """
                {"kind":"itemDetail","detail":{"item":{"number":3,"kind":"link","title":"a","source":"example.com",
                 "status":"blocked","blockedReason":"$reason","tags":[],"savedAt":"2026-11-26T05:03:00Z"},
                 "url":"https://example.com/a","handoffSummary":null,"allTags":[],"bundles":[],"bodyLength":null,"body":null,
                 "bodyFromImage":false,"originalUrl":null,"previewUrl":null}}
            """.trimIndent()

            // when
            val entry = entries(blocked).single() as TerminalEntryUi.ItemDetail

            // then
            assertEquals(label, entry.noBodyReason)
        }
    }

    @Test
    fun 본문못가져온파일자료일때_자세히보기를디코드하면_상태와본문없음이유가나오는지() {
        // given
        val blocked = """
            {"kind":"itemDetail","detail":{"item":{"number":3,"kind":"file","title":"a.pdf","source":"pdf",
             "status":"blocked","blockedReason":"encrypted","tags":[],"savedAt":"2026-11-26T05:03:00Z"},
             "url":null,"handoffSummary":null,"allTags":[],"bundles":[],"bodyLength":null,"body":null,
             "bodyFromImage":false,"originalUrl":"https://files/x","previewUrl":null}}
        """.trimIndent()

        // when
        val entry = entries(blocked).single() as TerminalEntryUi.ItemDetail

        // then
        val rows = entry.rows.associateBy { it.label }
        assertEquals("직접 넣음 · PDF", rows.getValue("출처").value)
        assertEquals("! 본문 못 가져옴: 암호 걸린 PDF", rows.getValue("상태").value)
        assertNull(entry.bodyHead)
        assertEquals("암호 걸린 PDF", entry.noBodyReason)
        assertEquals("https://files/x", entry.originalUrl)
    }

    @Test
    fun 찾아두기와연결목록일때_디코드하면_정책문구와한국날짜를쓰는지() {
        // given & when
        val saved = entries("""{"kind":"searchSaved","query":"결제","total":0,"already":false}""")
        val connections = entries(
            """{"kind":"connectionList","mcpUrl":"https://g/mcp","connections":[
                {"number":1,"client":"Claude","connectedAt":"2026-11-19T16:00:00Z","lastReadAt":"2026-11-21T00:00:00Z"}]}""",
        )

        // then
        assertEquals(listOf("찾아둠: 결제  0건", "맞는 자료가 저장되면 모임"), texts(saved))
        val plain = connections.filterIsInstance<TerminalEntryUi.PlainLine>().map { it.text }
        assertTrue(plain.contains("1  Claude  연결 11/20  읽음 11/21"))
    }

    @Test
    fun 북마크파일이8MB를넘었을때_디코드하면_상한과파일크기와나눠서다시칩이나오는지() {
        // given & when: COM-005 값
        val result = entries("""{"kind":"importTooLarge","bytes":10171187,"limitMegabytes":8}""")

        // then
        val line = result.single() as TerminalEntryUi.ChipLine
        assertEquals("가져오기 안 됨: 8MB 넘음 (9.7MB)  → 나눠서 다시: ", line.prefix)
        assertEquals(listOf("가져오기"), line.chips.map { it.command })
        assertEquals(TerminalTone.ERROR, line.tone)
    }

    @Test
    fun 공유한글이2MB를넘어실패했을때_디코드하면_COM005문구로상한과글크기가나오는지() {
        // given & when
        val result = entries(
            """{"kind":"shareFailed","items":[{"name":"긴 글","reason":{"kind":"textTooLarge","bytes":2306867,"limitMegabytes":2}}]}""",
        )

        // then
        assertEquals("긴 글 · 2MB 넘음 (글 · 2.2MB)", (result[1] as TerminalEntryUi.PlainLine).text)
    }

    @Test
    fun 가져오기가끝나고한도를넘었을때_디코드하면_COM005초과문구가나오는지() {
        // given & when: U4-B-06
        val result = entries(
            """{"kind":"importFinished","saved":8,"skipped":1,"failed":1,"overLimit":5,"failedUrls":["https://x"]}""",
        )

        // then
        assertEquals(
            listOf(
                "저장 8건 · 건너뜀 1건 (이미 저장됨) · 실패 1건",
                "가져옴 200건 · 건너뜀 5건 (한 번에 200건)",
            ),
            texts(result),
        )
        assertEquals("  실패: https://x", (result[1] as TerminalEntryUi.PlainLine).text)
    }

    @Test
    fun 샘플실패와연결끊기번호여럿일때_디코드하면_정책문구가나오는지() {
        // given & when: U4-B-04·U4-B-11
        val samplesFailed = entries("""{"kind":"samplesFailed"}""")
        val plugOneNumber = entries("""{"kind":"oneNumberOnly","command":"plug"}""")

        // then
        assertEquals(listOf(TerminalEntryUi.SamplesFailed), samplesFailed)
        assertEquals(listOf("번호 하나만  예: 연결 끊기 131"), texts(plugOneNumber))
    }

    @Test
    fun 고르기빼기와열기를번호없이쳤을때_디코드하면_명령별예시가나오는지() {
        // given
        val unpick = """{"kind":"missingArgument","command":"pick","sub":"unpick"}"""
        val peek = """{"kind":"missingArgument","command":"peek"}"""

        // when
        val state = decodeTerminalState("""{"limits":{"handoffInstant":5,"handoffFirstPage":10,"importMax":200,"uploadMaxMegabytes":20},"lines":[$unpick,$peek]}""")

        // then
        val lines = state.blocks.single().entries.map { (it as TextLine).emphasis }
        assertEquals(listOf("번호 없음  예: 고르기 빼기 131", "번호 없음  예: 열기 131"), lines)
    }
}
