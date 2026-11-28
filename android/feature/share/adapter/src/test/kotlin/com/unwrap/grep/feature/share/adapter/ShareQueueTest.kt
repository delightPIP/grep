package com.unwrap.grep.feature.share.adapter

import org.junit.Assert.assertEquals
import org.junit.Test

class ShareQueueTest {
    @Test
    fun 연결이끊겨다시시도결과일때_대기열걸음을정하면_한도전까지다시올리고한도에서멈추는지() {
        // given
        val offline = decodeShareSaveResult("""{"reason":"disconnected","result":"retry"}""")

        // when & then
        assertEquals(ShareSaveResult.Retry("disconnected"), offline)
        assertEquals(ShareWorkDecision.RETRY, shareWorkDecision(offline, attempt = 0))
        assertEquals(ShareWorkDecision.RETRY, shareWorkDecision(offline, attempt = MAX_ATTEMPTS - 2))
        assertEquals(ShareWorkDecision.FAILURE, shareWorkDecision(offline, attempt = MAX_ATTEMPTS - 1))
    }

    @Test
    fun 저장됐거나이미있거나휴지통에있을때_결과를읽으면_성공이고번호와제목을넘기는지() {
        // given & when
        val saved = decodeShareSaveResult("""{"kind":"link","number":7,"result":"saved","status":"received","title":"결제 가이드"}""")
        val duplicate = decodeShareSaveResult("""{"kind":"text","number":3,"result":"duplicate","status":"ready","title":"메모"}""")
        val inTrash = decodeShareSaveResult("""{"kind":"link","number":9,"result":"inTrash","status":"ready","title":"a"}""")

        // then
        assertEquals(ShareSaveResult.Stored(StoredKind.SAVED, 7, "결제 가이드", "link", "received"), saved)
        assertEquals(StoredKind.DUPLICATE, (duplicate as ShareSaveResult.Stored).kind)
        assertEquals(StoredKind.IN_TRASH, (inTrash as ShareSaveResult.Stored).kind)
        listOf(saved, duplicate, inTrash).forEach { assertEquals(ShareWorkDecision.SUCCESS, shareWorkDecision(it, attempt = 0)) }
    }

    @Test
    fun 로그인이없거나형식크기실패일때_대기열걸음을정하면_다시올리지않고멈추는지() {
        // given
        val results = listOf(
            decodeShareSaveResult("""{"result":"notSignedIn"}"""),
            decodeShareSaveResult("""{"result":"sessionExpired"}"""),
            decodeShareSaveResult("""{"reason":"tooLarge","result":"failed"}"""),
        )

        // when
        val decisions = results.map { shareWorkDecision(it, attempt = 0) }

        // then
        assertEquals(listOf(ShareSaveResult.NotSignedIn, ShareSaveResult.SessionExpired, ShareSaveResult.Failed("tooLarge")), results)
        assertEquals(List(3) { ShareWorkDecision.FAILURE }, decisions)
    }

    @Test
    fun 읽을수없는결과일때_결과를읽으면_서버오류로보고다시시도하는지() {
        // given & when
        val result = decodeShareSaveResult("깨진 값")

        // then
        assertEquals(ShareSaveResult.Retry("serverError"), result)
        assertEquals(ShareWorkDecision.RETRY, shareWorkDecision(result, attempt = 0))
    }
}
