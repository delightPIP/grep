package com.unwrap.grep.feature.share.adapter

import com.unwrap.grep.feature.share.ui.ShareFailure
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import java.io.File

class ShareQueueTest {
    @get:Rule
    val temp = TemporaryFolder()

    private val config = ShareRuntimeConfig("https://api", "https://sb", "anon")

    @Test
    fun 한도를넘는긴글을넣을때_입력을만들면_본문은캐시파일에두고경로만싣는지() {
        // given: 한글 5천 자는 UTF-8 15,000바이트로 WorkManager 입력 한도(10,240바이트)를 넘는다
        val text = "가".repeat(5_000)

        // when
        val data = ShareQueue.inputData(ShareItem.Text(text), config, "key", "owner", cacheDir = temp.root)

        // then
        assertEquals("text", data.getString(ShareQueue.KEY_KIND))
        assertEquals(true, data.getBoolean(ShareQueue.KEY_TEXT_IN_FILE, false))
        assertEquals(text, File(data.getString(ShareQueue.KEY_VALUE)!!).readText())
        assertEquals(text, ShareQueue.textValue(data))
    }

    @Test
    fun 짧은글을넣을때_입력을만들면_본문을그대로싣고파일을만들지않는지() {
        // given
        val text = "짧은 메모"

        // when
        val data = ShareQueue.inputData(ShareItem.Text(text), config, "key", "owner", cacheDir = temp.root)

        // then
        assertEquals(text, data.getString(ShareQueue.KEY_VALUE))
        assertEquals(text, ShareQueue.textValue(data))
        assertEquals(emptyList<File>(), temp.root.walkTopDown().filter { it.isFile }.toList())
    }

    @Test
    fun 긴글의캐시파일이사라졌을때_본문을읽으면_null인지() {
        // given
        val data = ShareQueue.inputData(ShareItem.Text("가".repeat(5_000)), config, "key", "owner", cacheDir = temp.root)
        File(data.getString(ShareQueue.KEY_VALUE)!!).delete()

        // when
        val text = ShareQueue.textValue(data)

        // then
        assertEquals(null, text)
    }

    @Test
    fun 다시시도상한은_MOB003값5회인지() {
        // core `ShareQueueRules.maxAttempts`와 같은 값(#336)
        assertEquals(5, MAX_ATTEMPTS)
    }

    @Test
    fun 연결이끊겨다시시도결과일때_대기열걸음을정하면_한도전까지다시올리고한도에서멈추는지() {
        // given
        val offline = decodeShareSaveResult("""{"reason":"disconnected","result":"retry"}""")

        // when & then
        assertEquals(ShareSaveResult.Retry(ShareFailure("disconnected")), offline)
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
    fun 형식크기실패일때_대기열걸음을정하면_다시올리지않고멈추는지() {
        // given
        val result = decodeShareSaveResult("""{"reason":"tooLarge","result":"failed"}""")

        // when
        val decision = shareWorkDecision(result, attempt = 0)

        // then
        assertEquals(ShareSaveResult.Failed(ShareFailure("tooLarge")), result)
        assertEquals(ShareWorkDecision.FAILURE, decision)
    }

    @Test
    fun 올리다세션이없어졌을때_대기열걸음을정하면_시도횟수와상관없이보존하고실패로알리지않는지() {
        // given
        val results = listOf(
            decodeShareSaveResult("""{"result":"notSignedIn"}"""),
            decodeShareSaveResult("""{"result":"sessionExpired"}"""),
        )

        // when
        val decisions = results.map { shareWorkDecision(it, attempt = MAX_ATTEMPTS) }

        // then: 다시 로그인하면 올릴 수 있으므로 끝내 실패가 아니다(MOB-003 규칙 9)
        assertEquals(listOf(ShareSaveResult.NotSignedIn, ShareSaveResult.SessionExpired), results)
        assertEquals(List(2) { ShareWorkDecision.HOLD }, decisions)
        assertEquals(listOf(null, null), results.map(::shareFailureToRemember))
    }

    @Test
    fun 올리기전일때_넣은계정과지금계정을견주면_세션이없는것과계정이바뀐것을가르는지() {
        // given & when & then
        assertEquals(null, shareOwnerMismatch(owner = "user-1", current = "user-1"))
        assertEquals(ShareSaveResult.NotSignedIn, shareOwnerMismatch(owner = "user-1", current = null))
        assertEquals(ShareSaveResult.AccountChanged, shareOwnerMismatch(owner = "user-1", current = "user-2"))
        // 넣은 계정을 모르면 누구에게도 저장하지 않는다
        assertEquals(ShareSaveResult.AccountChanged, shareOwnerMismatch(owner = null, current = "user-1"))
        assertEquals(ShareSaveResult.AccountChanged, shareOwnerMismatch(owner = null, current = null))
    }

    @Test
    fun 읽을수없는결과일때_결과를읽으면_서버오류로보고다시시도하는지() {
        // given & when
        val result = decodeShareSaveResult("깨진 값")

        // then
        assertEquals(ShareSaveResult.Retry(ShareFailure("serverError")), result)
        assertEquals(ShareWorkDecision.RETRY, shareWorkDecision(result, attempt = 0))
    }

    @Test
    fun 넣은뒤계정이바뀌었을때_대기열걸음을정하면_멈추고실패알림도남기지않는지() {
        // given & when & then
        assertEquals(ShareWorkDecision.FAILURE, shareWorkDecision(ShareSaveResult.AccountChanged, attempt = 0))
        assertEquals(null, shareFailureToRemember(ShareSaveResult.AccountChanged))
    }

    @Test
    fun 크기넘음실패일때_결과를읽으면_파일이름과크기를함께들고알림으로남기는지() {
        // given & when
        val result = decodeShareSaveResult("""{"bytes":25165824,"fileName":"a.pdf","reason":"tooLarge","result":"failed"}""")

        // then
        val expected = ShareFailure("tooLarge", fileName = "a.pdf", bytes = 25_165_824L)
        assertEquals(ShareSaveResult.Failed(expected), result)
        assertEquals(expected, shareFailureToRemember(result))
    }
}
