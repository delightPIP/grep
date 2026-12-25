package com.unwrap.grep.feature.share.adapter

import androidx.work.Data
import com.unwrap.grep.core.AndroidAuthPort
import com.unwrap.grep.core.AuthConfig
import com.unwrap.grep.core.AuthEvents
import com.unwrap.grep.core.AuthSessionStorage
import com.unwrap.grep.core.StoredSession
import com.unwrap.grep.feature.share.ui.ShareFailure
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import java.io.File
import java.util.Base64
import java.util.UUID

/**
 * 공유를 올리다 세션이 만료된 뒤의 흐름(MOB-003 규칙 7·9). 앱(`MainActivity`)처럼 로그아웃 알림에 보존함 비우기를 걸고,
 * 실제 인증 포트로 만료와 로그아웃을 일으킨다. 기기 저장소와 WorkManager 자리만 대역이다.
 */
class ShareSessionExpiryTest {
    @get:Rule
    val temp = TemporaryFolder()

    private val session = SessionStub()
    private val storage = HeldStorageStub()
    private val enqueued = mutableListOf<Data>()
    private val shares = HeldShares(
        storage = storage,
        currentSubject = { session.load()?.accessToken?.let(::jwtSubject) },
        enqueue = { enqueued += it },
    )
    private val auth = AndroidAuthPort(
        config = AuthConfig(supabaseUrl = "", supabaseAnonKey = ""),
        storage = session,
        openBrowser = { false },
        postToMain = { it() },
        postDelayedToMain = { _, _ -> },
    )

    @Before
    fun connectSignOut() {
        AuthEvents.onSignedOut = shares::clear
        session.signIn("user-1")
    }

    @After
    fun disconnectSignOut() {
        AuthEvents.onSignedOut = null
        auth.shutdown()
    }

    @Test
    fun 올리다세션이만료됐을때_같은계정으로다시로그인하면_파일과함께남았다가한번만대기열에들어가는지() {
        // given
        val input = fileInput("a.pdf", owner = "user-1")
        val decision = settle(ShareSaveResult.SessionExpired, input)
        auth.clearExpiredSession {}
        shares.release()
        val enqueuedBeforeSignIn = enqueued.toList()

        // when
        session.signIn("user-1")
        shares.release()
        shares.release()

        // then
        assertEquals(ShareWorkDecision.HOLD, decision)
        assertEquals(emptyList<Data>(), enqueuedBeforeSignIn)
        assertEquals(listOf(input), enqueued)
        assertTrue(ShareQueue.storedFile(input)!!.exists())
    }

    @Test
    fun 보존한공유가있을때_다른계정으로로그인하면_올리지않고파일과함께버리는지() {
        // given
        val input = fileInput("a.pdf", owner = "user-1")
        settle(ShareSaveResult.NotSignedIn, input)
        auth.clearExpiredSession {}

        // when
        session.signIn("user-2")
        shares.release()
        session.signIn("user-1")
        shares.release()

        // then: 한 번 버린 것은 앞 계정이 돌아와도 되살아나지 않는다
        assertEquals(emptyList<Data>(), enqueued)
        assertFalse(ShareQueue.storedFile(input)!!.exists())
    }

    @Test
    fun 보존한공유가있을때_사용자가로그아웃하면_같은계정으로로그인해도올리지않는지() {
        // given
        settle(ShareSaveResult.SessionExpired, linkInput("https://a.com", owner = "user-1"))

        // when
        auth.signOut {}
        session.signIn("user-1")
        shares.release()

        // then
        assertEquals(emptyList<Data>(), enqueued)
    }

    @Test
    fun 공유시트가로그인안됨을보였을때_그작업을버리면_다른보존만남는지() {
        // given
        val shown = UUID.randomUUID()
        val shownInput = fileInput("a.pdf", owner = "user-1")
        val other = linkInput("https://b.com", owner = "user-1")
        settle(ShareSaveResult.SessionExpired, shownInput, workId = shown)
        settle(ShareSaveResult.SessionExpired, other)

        // when
        shares.discard(shown)
        shares.release()

        // then
        assertEquals(listOf(other), enqueued)
        assertFalse(ShareQueue.storedFile(shownInput)!!.exists())
    }

    @Test
    fun 기기에쓰지못할때_만료된공유를보존하면_파일을남기고다시시도하는지() {
        // given
        storage.isFull = true
        val input = fileInput("a.pdf", owner = "user-1")

        // when
        val decision = settle(ShareSaveResult.SessionExpired, input)

        // then
        assertEquals(ShareWorkDecision.RETRY, decision)
        assertTrue(ShareQueue.storedFile(input)!!.exists())
    }

    @Test
    fun 끝내실패했을때_작업을마치면_보존하지않고파일을지우고넣은계정과함께알림을남기는지() {
        // given
        val input = fileInput("a.pdf", owner = "user-1")
        val remembered = mutableListOf<RememberedShareFailure>()
        val failure = ShareFailure("unsupportedFormat", fileExtension = "zip")

        // when
        val decision = settle(ShareSaveResult.Failed(failure), input, remember = { remembered += it })

        // then
        assertEquals(ShareWorkDecision.FAILURE, decision)
        assertEquals(listOf(RememberedShareFailure("a.pdf", failure, ownerSubject = "user-1")), remembered)
        assertEquals(null, storage.load())
        assertFalse(ShareQueue.storedFile(input)!!.exists())
    }

    private fun settle(
        result: ShareSaveResult,
        input: Data,
        workId: UUID = UUID.randomUUID(),
        remember: (RememberedShareFailure) -> Unit = { throw AssertionError("알리지 않아야 한다: $it") },
    ) = settleShareWork(result, attempt = 0, input = input, hold = { shares.hold(workId, it) }, remember = remember)

    private fun fileInput(name: String, owner: String): Data {
        val file = File(temp.root, "${UUID.randomUUID()}-$name").apply { writeText("내용") }
        return input(ShareItem.File(file.path, name, file.length()), owner)
    }

    private fun linkInput(url: String, owner: String) = input(ShareItem.Link(url), owner)

    private fun input(item: ShareItem, owner: String) = ShareQueue.inputData(
        item,
        ShareRuntimeConfig("https://api", "https://sb", "anon"),
        idempotencyKey = UUID.randomUUID().toString(),
        owner = owner,
        directory = temp.root,
    )
}

private class SessionStub : AuthSessionStorage {
    private var session: StoredSession? = null

    fun signIn(subject: String) {
        val payload = Base64.getUrlEncoder().withoutPadding().encodeToString("""{"sub":"$subject"}""".toByteArray())
        save(StoredSession("h.$payload.s", refreshToken = "", expiresAtEpochSeconds = Long.MAX_VALUE))
    }

    override fun load(): StoredSession? = session

    override fun save(session: StoredSession) {
        this.session = session
    }

    override fun clear() {
        session = null
    }
}

private class HeldStorageStub : HeldShareStorage {
    private var json: String? = null
    var isFull = false

    override fun load(): String? = json

    override fun save(json: String): Boolean {
        if (isFull) return false
        this.json = json
        return true
    }
}
