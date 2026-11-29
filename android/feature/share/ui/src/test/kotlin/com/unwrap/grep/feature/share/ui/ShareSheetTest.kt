package com.unwrap.grep.feature.share.ui

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class ShareSheetTest {
    @Test
    fun 링크만받아저장했을때_줄을만들면_저장됨과본문못가져옴경고인지() {
        // given & when
        val lines = shareLines(ShareRowState.Saved("https://a.com", "결제 가이드", bodyArrived = false))

        // then
        assertEquals(listOf("저장됨  결제 가이드", "본문 못 가져옴: 공유된 것이 링크뿐"), lines.map { it.text })
        assertEquals(listOf(ShareTone.OK, ShareTone.WARN), lines.map { it.tone })
    }

    @Test
    fun 이미저장됐거나로그인안됐을때_줄을만들면_터미널과같은문구인지() {
        // given & when & then
        assertEquals("이미 저장됨 → 7번 (새로 만들지 않음)", shareLines(ShareRowState.Duplicate("a", 7)).single().text)
        assertEquals("휴지통에 있음 → 9번. 되살리기 9", shareLines(ShareRowState.InTrash("a", 9)).single().text)
        assertEquals("저장 안 됨: 로그인 안 됨 → 그렙 앱에서 로그인", shareLines(ShareRowState.NotSignedIn("a")).single().text)
        assertEquals(
            "저장 안 됨: 20MB 넘음 (a.pdf · 24MB)  a.pdf",
            shareLines(ShareRowState.Failed("a.pdf", ShareFailure("tooLarge", "a.pdf", 25_165_824L))).single().text,
        )
        assertEquals("저장 안 됨: 받지 않는 형식 (.zip)  a.zip", shareLines(ShareRowState.Failed("a.zip", ShareFailure("unsupportedFormat", fileExtension = "zip"))).single().text)
        assertEquals("올리기 대기  https://a.com", shareLines(ShareRowState.Waiting("https://a.com")).single().text)
    }

    @Test
    fun 모두저장됐거나대기열에있을때_닫기를정하면_저절로닫고이미저장됨이있으면닫지않는지() {
        // given
        val settled = listOf(ShareRowState.Saved("a", "a", true), ShareRowState.Waiting("b"))
        val withDuplicate = settled + ShareRowState.Duplicate("c", 3)

        // when & then
        assertTrue(shareSheetClosesByItself(settled))
        assertFalse(shareSheetClosesByItself(withDuplicate))
        assertFalse(shareSheetClosesByItself(listOf(ShareRowState.Saving("a"))))
        assertFalse(shareSheetClosesByItself(emptyList()))
    }

    @Test
    fun 여러건일때_머리를만들면_건수를붙이고로그인안됨이있으면앱열기를보이는지() {
        // given
        val rows = listOf(ShareRowState.Saving("a"), ShareRowState.NotSignedIn("b"))

        // when & then
        assertEquals("그렙에 저장 · 2건", shareSheetTitle(rows))
        assertEquals("그렙에 저장", shareSheetTitle(rows.take(1)))
        assertTrue(shareSheetNeedsSignIn(rows))
    }

    @Test
    fun 여러건이모두끝났을때_결과를세면_이미저장됨을따로세는지() {
        // given
        val rows = listOf(
            ShareRowState.Saved("a", "a", true),
            ShareRowState.Saved("b", "b", false),
            ShareRowState.Duplicate("c", 3),
            ShareRowState.Waiting("d"),
        )

        // when & then
        assertEquals("저장 2건 · 이미 저장됨 1건 · 올리기 대기 1건", shareResultCount(rows))
        assertEquals(null, shareResultCount(rows + ShareRowState.Saving("e")))
        assertEquals(null, shareResultCount(rows.take(1)))
    }
}
