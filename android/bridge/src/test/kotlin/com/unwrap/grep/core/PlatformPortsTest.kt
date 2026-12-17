package com.unwrap.grep.core

import com.unwrap.grep.generated.AuthProvider
import com.unwrap.grep.generated.ClipboardError
import com.unwrap.grep.generated.FileUploadError
import com.unwrap.grep.generated.HistoryRecord
import com.unwrap.grep.generated.SaveFailure
import com.unwrap.grep.generated.ShareFailureInboxError
import com.unwrap.grep.generated.ShareFailureNotice
import com.unwrap.grep.generated.ShellResult
import com.unwrap.grep.generated.SignInFailureReason
import com.unwrap.grep.generated.SignInResult
import org.junit.Assert.assertEquals
import org.junit.Test

class PlatformPortsTest {
    @Test
    fun 기록을저장했을때_다시읽으면_계정과본문이그대로나오는지() {
        // given
        val map = mutableMapOf<String, String>()
        val store = mapHistoryStore(map)
        store.save(HistoryRecord(subject = "user-1", payload = "{\"lines\":[]}")) {}

        // when
        var loaded: ShellResult<HistoryRecord?, *>? = null
        store.load { loaded = it }

        // then
        assertEquals(ShellResult.Success(HistoryRecord(subject = "user-1", payload = "{\"lines\":[]}")), loaded)
    }

    @Test
    fun 기록을지웠을때_다시읽으면_null을돌려주는지() {
        // given
        val map = mutableMapOf("subject" to "user-1", "payload" to "{}")
        val store = mapHistoryStore(map)
        store.clear {}

        // when
        var loaded: ShellResult<HistoryRecord?, *>? = null
        store.load { loaded = it }

        // then
        assertEquals(ShellResult.Success(null), loaded)
    }

    @Test
    fun 클립보드복사를요청했을때_OS가거부하면_denied로답하는지() {
        // given
        val port = AndroidClipboardPort(copyText = { false })

        // when
        var result: ShellResult<Unit, ClipboardError>? = null
        port.copy("복사할 글") { result = it }

        // then
        assertEquals(ShellResult.Failure(ClipboardError.Denied), result)
    }

    @Test
    fun 등록되지않은파일을업로드할때_실행하면_missingFile로실패하는지() {
        // given
        val port = AndroidFilePort()

        // when
        var result: ShellResult<Unit, FileUploadError>? = null
        port.upload("unknown-file", "https://example.com/upload") { result = it }

        // then
        assertEquals(ShellResult.Failure(FileUploadError.MissingFile), result)
        port.shutdown()
    }

    @Test
    fun 유효한세션이저장되어있을때_토큰을요청하면_저장된접근토큰을돌려주는지() {
        // given
        val storage = InMemorySessionStorage(
            StoredSession(accessToken = "tok-123", refreshToken = "ref-1", expiresAtEpochSeconds = 2_000L),
        )
        val port = AndroidAuthPort(
            config = AuthConfig("https://example.supabase.co", "anon-key"),
            storage = storage,
            openBrowser = { true },
            nowEpochSeconds = { 1_000L },
            postToMain = { it() },
            postDelayedToMain = { _, _ -> },
        )

        // when
        var result: ShellResult<String?, *>? = null
        port.accessToken { result = it }

        // then
        assertEquals(ShellResult.Success("tok-123"), result)
        port.shutdown()
    }

    @Test
    fun Supabase설정이비어있을때_로그인을시도하면_denied로실패하는지() {
        // given
        val port = AndroidAuthPort(
            config = AuthConfig("", ""),
            storage = InMemorySessionStorage(null),
            openBrowser = { true },
            postToMain = { it() },
            postDelayedToMain = { _, _ -> },
        )

        // when
        var result: ShellResult<SignInResult, *>? = null
        port.signIn(AuthProvider.Google) { result = it }

        // then
        assertEquals(ShellResult.Success(SignInResult.Failed(reason = SignInFailureReason.Denied)), result)
        port.shutdown()
    }

    @Test
    fun 쌓인공유실패가있을때_꺼내면_생성모델로돌려주는지() {
        // given
        val inbox = JsonShareFailureInbox { """[{"name":"a.zip","reason":{"kind":"unsupportedFormat","fileExtension":"zip"}}]""" }

        // when
        var result: ShellResult<List<ShareFailureNotice>, ShareFailureInboxError>? = null
        inbox.take { result = it }

        // then
        assertEquals(
            ShellResult.Success(listOf(ShareFailureNotice(name = "a.zip", reason = SaveFailure.UnsupportedFormat(fileExtension = "zip")))),
            result,
        )
    }

    @Test
    fun 공유실패를읽지못할때_꺼내면_unavailable로실패하는지() {
        // given
        val inbox = JsonShareFailureInbox { "깨진 JSON" }

        // when
        var result: ShellResult<List<ShareFailureNotice>, ShareFailureInboxError>? = null
        inbox.take { result = it }

        // then
        assertEquals(ShellResult.Failure(ShareFailureInboxError.Unavailable), result)
    }

    private fun mapHistoryStore(map: MutableMap<String, String>) = SharedPrefsHistoryStore(
        readValue = { map[it] },
        writeValues = { subject, payload ->
            map["subject"] = subject
            map["payload"] = payload
        },
        clearValues = { map.clear() },
    )
}

internal class InMemorySessionStorage(
    private var current: StoredSession?,
) : AuthSessionStorage {
    override fun load(): StoredSession? = current
    override fun save(session: StoredSession) { current = session }
    override fun clear() { current = null }
}
