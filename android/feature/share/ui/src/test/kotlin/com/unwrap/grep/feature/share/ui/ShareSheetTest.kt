package com.unwrap.grep.feature.share.ui

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class ShareSheetTest {
    private fun saved(label: String, number: Int, kind: String = "링크", body: Boolean = true) =
        ShareRowState.Saved(label, number, kind, bodyArrived = body)

    @Test
    fun 한건저장됐을때_시트를만들면_번호와요약생성중이고저절로닫힌다고알리는지() {
        // given & when
        val content = shareSheetContent(listOf(saved("https://a.com", 42)))

        // then
        assertEquals(ShareLine(ShareTone.OK, "저장됨 → 42번"), content.headline)
        assertEquals(listOf(ShareLine(ShareTone.PLAIN, "요약 생성 중")), content.body)
        assertEquals("→ 2초 뒤 닫힘 · 시트에 손대면 멈춤", content.footer)
    }

    @Test
    fun 링크만받아저장했을때_시트를만들면_요약대신본문못가져옴경고인지() {
        // given & when
        val content = shareSheetContent(listOf(saved("https://a.com", 42, body = false)))

        // then
        assertEquals(listOf(ShareLine(ShareTone.WARN, "본문 못 가져옴: 공유된 것이 링크뿐")), content.body)
    }

    @Test
    fun 이미저장됐거나휴지통에있을때_시트를만들면_정책문구이고닫힘안내가없는지() {
        // given & when
        val duplicate = shareSheetContent(listOf(ShareRowState.Duplicate("a", 7)))
        val inTrash = shareSheetContent(listOf(ShareRowState.InTrash("a", 9)))

        // then
        assertEquals(ShareLine(ShareTone.WARN, "이미 저장됨 → 7번"), duplicate.headline)
        assertTrue(duplicate.body.isEmpty())
        assertNull(duplicate.footer)
        assertEquals(ShareLine(ShareTone.WARN, "휴지통에 있음 → 9번. 되살리기 9"), inTrash.headline)
    }

    @Test
    fun 로그인전일때_시트를만들면_저장안됨제목과앱에서로그인본문인지() {
        // given & when
        val content = shareSheetContent(listOf(ShareRowState.NotSignedIn("a"), ShareRowState.NotSignedIn("b")))

        // then
        assertEquals(ShareLine(ShareTone.ERROR, "저장 안 됨: 로그인 안 됨"), content.headline)
        assertEquals(listOf(ShareLine(ShareTone.PLAIN, "그렙 앱에서 로그인")), content.body)
        assertEquals("→ 닫기를 누를 때까지 열림", content.footer)
    }

    @Test
    fun 연결이없어대기열에있을때_시트를만들면_건수와연결되면올림인지() {
        // given & when
        val content = shareSheetContent(listOf(ShareRowState.Waiting("a"), ShareRowState.Waiting("b")))

        // then
        assertEquals(ShareLine(ShareTone.MUTED, "올리기 대기 2건"), content.headline)
        assertEquals(listOf(ShareLine(ShareTone.PLAIN, "연결되면 올림")), content.body)
    }

    @Test
    fun 공유한글이2MB를넘어거절됐을때_시트를만들면_COM005문구로상한과글크기를보이는지() {
        // given & when & then
        assertEquals(
            ShareLine(ShareTone.ERROR, "저장 안 됨: 2MB 넘음 (글 · 2.2MB)"),
            shareSheetContent(listOf(ShareRowState.Failed("긴 글", ShareFailure("textTooLarge", bytes = 2_306_867L)))).headline,
        )
    }

    @Test
    fun 형식이나크기로거절됐을때_시트를만들면_COM004문구그대로인지() {
        // given & when & then
        assertEquals(
            ShareLine(ShareTone.ERROR, "저장 안 됨: 20MB 넘음 (a.pdf · 24MB)"),
            shareSheetContent(listOf(ShareRowState.Failed("a.pdf", ShareFailure("tooLarge", "a.pdf", 25_165_824L)))).headline,
        )
        assertEquals(
            ShareLine(ShareTone.ERROR, "저장 안 됨: 받지 않는 형식 (.zip)"),
            shareSheetContent(listOf(ShareRowState.Failed("a.zip", ShareFailure("unsupportedFormat", fileExtension = "zip")))).headline,
        )
    }

    @Test
    fun 여러건이모두끝났을때_시트를만들면_저장건수와종류별건수와이미저장됨실패를따로세는지() {
        // given
        val rows = listOf(
            saved("a", 1, "링크"),
            saved("b", 2, "이미지"),
            saved("c", 3, "링크"),
            ShareRowState.Duplicate("d", 4),
            ShareRowState.Failed("e.zip", ShareFailure("unsupportedFormat", fileExtension = "zip")),
        )

        // when
        val content = shareSheetContent(rows)

        // then
        assertEquals(ShareLine(ShareTone.OK, "저장됨 3건"), content.headline)
        assertEquals(listOf(ShareLine(ShareTone.PLAIN, "링크 2 · 이미지 1 · 이미 저장됨 1건 · 실패 1건")), content.body)
    }

    @Test
    fun 여러건이모두이미저장됐을때_시트를만들면_이미저장됨건수를제목으로쓰고저절로닫는지() {
        // given: 휴지통에 있는 것도 이미 저장된 것으로 센다
        val rows = listOf(ShareRowState.Duplicate("a", 4), ShareRowState.InTrash("b", 5))

        // when
        val content = shareSheetContent(rows)

        // then: MOB-003 사용자 문구
        assertEquals(ShareLine(ShareTone.OK, "이미 저장됨 2건"), content.headline)
        assertTrue(content.body.isEmpty())
        assertEquals("→ 2초 뒤 닫힘 · 시트에 손대면 멈춤", content.footer)
        assertTrue(shareSheetClosesByItself(rows))
    }

    @Test
    fun 한건만이미저장됐을때_닫기를정하면_사용자가읽도록닫지않는지() {
        // given & when & then
        assertFalse(shareSheetClosesByItself(listOf(ShareRowState.Duplicate("a", 4))))
    }

    @Test
    fun 아직올리는중일때_시트를만들면_저장하는중과받은것이름인지() {
        // given & when
        val content = shareSheetContent(listOf(ShareRowState.Saving("https://a.com"), saved("b", 2)))

        // then
        assertEquals(ShareLine(ShareTone.PLAIN, "저장하는 중"), content.headline)
        assertEquals(listOf(ShareLine(ShareTone.PLAIN, "https://a.com")), content.body)
        assertNull(content.footer)
    }

    @Test
    fun 모두저장됐거나대기열에있을때_닫기를정하면_저절로닫고이미저장됨이있으면닫지않는지() {
        // given
        val settled = listOf(saved("a", 1), ShareRowState.Waiting("b"))
        val withDuplicate = settled + ShareRowState.Duplicate("c", 3)

        // when & then
        assertTrue(shareSheetClosesByItself(settled))
        assertFalse(shareSheetClosesByItself(withDuplicate))
        assertFalse(shareSheetClosesByItself(listOf(ShareRowState.Saving("a"))))
        assertFalse(shareSheetClosesByItself(emptyList()))
    }

    @Test
    fun 로그인안됨이있을때_앱열기를보이는지() {
        // given & when & then
        assertTrue(shareSheetNeedsSignIn(listOf(ShareRowState.Saving("a"), ShareRowState.NotSignedIn("b"))))
        assertFalse(shareSheetNeedsSignIn(listOf(saved("a", 1))))
    }

    @Test
    fun 저장한자료종류일때_종류낱말을만들면_PDF는PDF로쓰는지() {
        // given & when & then
        assertEquals("링크", shareKindWord("link", "https://a.com"))
        assertEquals("글", shareKindWord("text", "메모"))
        assertEquals("이미지", shareKindWord("image", "a.png"))
        assertEquals("PDF", shareKindWord("file", "회고.pdf"))
        assertEquals("파일", shareKindWord("file", "a.docx"))
    }
}
