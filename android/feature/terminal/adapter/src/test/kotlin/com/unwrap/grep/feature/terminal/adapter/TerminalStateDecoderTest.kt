package com.unwrap.grep.feature.terminal.adapter

import com.unwrap.grep.feature.terminal.ui.TerminalEntryUi
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class TerminalStateDecoderTest {
    @Test
    fun 고르기와5건초과확인JSON이있을때_디코드하면_선택수와낱말버튼이생성되는지() {
        // given
        val json = """
            {
              "input": "",
              "isOffline": false,
              "itemCount": 23,
              "processingCount": 0,
              "selection": [{"number": 131, "title": "웹훅 정책"}],
              "limits": {"handoffInstant": 5, "handoffFirstPage": 10, "importMax": 200, "uploadMaxMegabytes": 20},
              "lines": [
                {"kind": "prompt", "text": "고르기 131"},
                {"kind": "picked", "items": [{"number": 131, "title": "웹훅 정책"}]},
                {"kind": "prompt", "text": "넘기기"},
                {"kind": "handoffConfirm", "total": 23}
              ]
            }
        """.trimIndent()

        // when
        val state = decodeTerminalState(json)

        // then
        assertEquals("넘기기", state.windowTitle)
        assertEquals("자료 23 · 선택 1", state.statusText)
        assertEquals(2, state.blocks.size)
        val confirm = state.blocks[1].entries.single() as TerminalEntryUi.HandoffConfirm
        assertEquals("23건: 바로 복사 안 함 (5건 초과)", confirm.warningLine)
        assertEquals(listOf("앞10", "전부", "취소"), confirm.choices.map { it.command })
    }

    @Test
    fun 고른줄JSON일때_디코드하면_넘기기는바로실행하고묶음은입력줄에찍는따로누르는곳인지() {
        // given
        val json = """
            {"input":"","isOffline":false,"itemCount":3,"processingCount":0,
             "selection":[{"number":1,"title":"가"}],
             "limits":{"handoffInstant":5,"handoffFirstPage":10,"importMax":200,"uploadMaxMegabytes":20},
             "lines":[{"kind":"prompt","text":"고르기 1"},{"kind":"picked","items":[{"number":1,"title":"가"}]}]}
        """.trimIndent()

        // when
        val hint = decodeTerminalState(json).blocks.single().entries[1] as TerminalEntryUi.CommandHint

        // then: 명령 하나가 칩 하나, 인자가 필요한 `묶음 _`는 입력줄에 찍는다(MOB-002)
        assertEquals("넘기기", hint.command)
        assertEquals(true, hint.submitImmediately)
        assertEquals(TerminalEntryUi.HintAlternative(joiner = " 또는 ", label = "묶음 <이름>", prefill = "묶음 "), hint.alternative)
        assertEquals("", hint.suffix)
    }

    @Test
    fun 넘기기완료와도움말JSON이있을때_디코드하면_복사요약과13줄목록이나오는지() {
        // given
        val json = """
            {
              "input": "",
              "isOffline": false,
              "itemCount": 14,
              "processingCount": 1,
              "selection": [],
              "limits": {"handoffInstant": 5, "handoffFirstPage": 10, "importMax": 200, "uploadMaxMegabytes": 20},
              "lines": [
                {"kind": "prompt", "text": "넘기기"},
                {"kind": "handedOff", "result": {
                  "items": [{"number": 131, "title": "웹훅 정책"}],
                  "charCount": 1248,
                  "missingSummaryCount": 1,
                  "text": "미리보기 본문"
                }},
                {"kind": "prompt", "text": "도움말"},
                {"kind": "guide"}
              ]
            }
        """.trimIndent()

        // when
        val state = decodeTerminalState(json)

        // then
        val handedOff = state.blocks[0].entries.single() as TerminalEntryUi.HandedOff
        assertEquals("복사됨  1건 · 1,248자 (제목·출처·저장 시각·요약)", handedOff.summaryLine)
        assertEquals(1, handedOff.missingSummaryCount)
        val guide = state.blocks[1].entries.single() as TerminalEntryUi.Guide
        assertEquals(13, guide.rows.size)
    }

    @Test
    fun 저장한자료의처리가끝났을때_디코드하면_요약생성중자리에처리결과가나오는지() {
        // given: ARC-005 규칙 10. 끝나면 한 줄 요약, 막히거나 실패하면 그 문구
        fun saved(fields: String) =
            """{"kind":"saved","item":{"number":7,"kind":"link","title":"결제 가이드","source":"a.com",$fields,"tags":[],"savedAt":"2026-11-26T05:03:00Z"}}"""
        val lines = listOf(
            saved(""""status":"ready","listSummary":"카드 결제 흐름 정리""""),
            saved(""""status":"blocked","blockedReason":"login_required""""),
            saved(""""status":"failed""""),
            saved(""""status":"processing""""),
        ).joinToString(",")

        // when
        val state = decodeTerminalState("""{"limits":{"handoffInstant":5,"handoffFirstPage":10,"importMax":200,"uploadMaxMegabytes":20},"lines":[$lines]}""")

        // then
        val shown = state.blocks.single().entries.map { it as TerminalEntryUi.TextLine }.map { "${it.symbol} ${it.emphasis}".trim() }
        assertEquals(
            listOf(
                "✓ 저장됨  결제 가이드 (a.com)",
                "카드 결제 흐름 정리",
                "✓ 저장됨  결제 가이드 (a.com)",
                "! 본문 못 가져옴: 로그인 필요  제목·링크만 저장",
                "✓ 저장됨  결제 가이드 (a.com)",
                "! 요약 못 만듦  제목·출처만 넘김",
                "✓ 저장됨  결제 가이드 (a.com)",
                "· 요약 생성 중",
            ),
            shown,
        )
    }

    @Test
    fun 넘기기5건초과확인일때_디코드하면_취소선택지는빈입력을보내는지() {
        // given: 낱말 `취소`를 보내면 core가 `· 취소됨` 뒤 그 낱말을 명령으로 실행해 `없는 명령: 취소`가 붙는다(COM-007 규칙 5·6)
        val json = """{"limits":{"handoffInstant":5,"handoffFirstPage":10,"importMax":200,"uploadMaxMegabytes":20},"lines":[{"kind":"handoffConfirm","total":23}]}"""

        // when
        val confirm = decodeTerminalState(json).blocks.single().entries.single() as TerminalEntryUi.HandoffConfirm

        // then
        assertEquals(listOf("앞10", "전부", ""), confirm.choices.map { it.input })
        assertEquals(listOf("앞10", "전부", "취소"), confirm.choices.map { it.command })
    }

    @Test
    fun 열어둔자세히보기가있을때_디코드하면_출력줄과따로그값을싣는지() {
        // given: 출력 줄은 처리 중인 채로 남고 열어 둔 자세히 보기는 처리가 끝난 값이다(ARC-011 규칙 9)
        fun detail(status: String, summary: String) =
            """{"item":{"number":7,"kind":"link","title":"결제 가이드","source":"a.com","status":"$status","tags":[],"savedAt":"2026-11-26T05:03:00Z"},
               "url":null,"handoffSummary":$summary,"allTags":[],"bundles":[],"bodyLength":null,"body":null,"bodyFromImage":false,
               "originalUrl":null,"previewUrl":null}"""
        val json = """{"limits":{"handoffInstant":5,"handoffFirstPage":10,"importMax":200,"uploadMaxMegabytes":20},
            "lines":[{"kind":"itemDetail","detail":${detail("processing", "null")}}],
            "openedDetail":${detail("ready", "\"끝난 요약\"")}}"""

        // when
        val state = decodeTerminalState(json)

        // then
        val line = state.blocks.single().entries.single() as TerminalEntryUi.ItemDetail
        assertEquals(listOf("· 요약 생성 중"), line.rows.filter { it.label == "상태" }.map { it.value })
        val opened = state.openedDetail
        assertEquals(7, opened?.number)
        assertEquals(emptyList<String>(), opened?.rows.orEmpty().filter { it.label == "상태" }.map { it.value })
        assertEquals(true, opened?.rows.orEmpty().any { it.value.contains("끝난 요약") })
    }

    @Test
    fun 넘길때지운자료가있었을때_디코드하면_빠진자료건수를싣는지() {
        // given: ARC-003 규칙 10
        val json = """
            {
              "input": "",
              "isOffline": false,
              "itemCount": 14,
              "processingCount": 0,
              "selection": [],
              "limits": {"handoffInstant": 5, "handoffFirstPage": 10, "importMax": 200, "uploadMaxMegabytes": 20},
              "lines": [
                {"kind": "prompt", "text": "넘기기 결제조사"},
                {"kind": "handedOff", "result": {
                  "items": [{"number": 131, "title": "웹훅 정책"}],
                  "charCount": 1248,
                  "missingSummaryCount": 0,
                  "removedCount": 2,
                  "text": "미리보기 본문"
                }}
              ]
            }
        """.trimIndent()

        // when
        val handedOff = decodeTerminalState(json).blocks[0].entries.single() as TerminalEntryUi.HandedOff

        // then
        assertEquals(2, handedOff.removedCount)
    }

    @Test
    fun 넘길때지운자료가없었을때_디코드하면_빠진자료건수가0인지() {
        // given
        val json = """
            {
              "input": "",
              "isOffline": false,
              "itemCount": 14,
              "processingCount": 0,
              "selection": [],
              "limits": {"handoffInstant": 5, "handoffFirstPage": 10, "importMax": 200, "uploadMaxMegabytes": 20},
              "lines": [
                {"kind": "prompt", "text": "넘기기"},
                {"kind": "handedOff", "result": {
                  "items": [{"number": 131, "title": "웹훅 정책"}],
                  "charCount": 1248,
                  "missingSummaryCount": 0,
                  "text": "미리보기 본문"
                }}
              ]
            }
        """.trimIndent()

        // when
        val handedOff = decodeTerminalState(json).blocks[0].entries.single() as TerminalEntryUi.HandedOff

        // then
        assertEquals(0, handedOff.removedCount)
    }

    @Test
    fun 없는명령JSON이있을때_디코드하면_실패블록으로표시되는지() {
        // given
        val json = """
            {
              "input": "",
              "isOffline": false,
              "itemCount": 0,
              "processingCount": 0,
              "selection": [],
              "limits": {"handoffInstant": 5, "handoffFirstPage": 10, "importMax": 200, "uploadMaxMegabytes": 20},
              "lines": [
                {"kind": "prompt", "text": "없는거"},
                {"kind": "unknownCommand", "name": "없는거", "suggestion": null}
              ]
            }
        """.trimIndent()

        // when
        val state = decodeTerminalState(json)

        // then
        assertTrue(state.blocks.single().failed)
        val entries = state.blocks.single().entries
        val line = entries.first() as TerminalEntryUi.TextLine
        assertEquals("없는 명령:", line.emphasis)
        assertEquals(" 없는거", line.tail)
        // 웹 `UnknownCommandLines`: 제안이 없으면 `→ 명령 목록: 도움말`.
        val hint = entries[1] as TerminalEntryUi.ChipLine
        assertEquals("→ 명령 목록: ", hint.prefix)
        assertEquals("도움말", hint.chips.single().command)
    }
}
