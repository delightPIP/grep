package com.unwrap.grep.core

import com.sun.net.httpserver.HttpServer
import com.unwrap.grep.generated.AuthServiceError
import com.unwrap.grep.generated.ShellResult
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import java.net.InetSocketAddress
import java.util.concurrent.CopyOnWriteArrayList
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

/** 로그아웃이 Supabase에 보내는 폐기 범위(ACC-002 규칙 3·4). `scope`가 없으면 Supabase는 모든 기기를 끊는다. */
class AndroidAuthPortSignOutTest {
    private lateinit var server: HttpServer
    private val logoutRequests = CopyOnWriteArrayList<String>()

    /** 로그아웃 요청에 돌려줄 상태 코드. */
    @Volatile
    private var logoutStatus = 204

    @Before
    fun startServer() {
        server = HttpServer.create(InetSocketAddress("127.0.0.1", 0), 0)
        server.createContext("/auth/v1/logout") { exchange ->
            logoutRequests += exchange.requestURI.toString()
            exchange.sendResponseHeaders(logoutStatus, -1)
            exchange.close()
        }
        server.start()
    }

    @After
    fun stopServer() {
        server.stop(0)
    }

    @Test
    fun 세션이있을때_로그아웃하면_이기기범위로폐기를요청하는지() {
        // given
        val storage = signedInStorage()
        val port = port(storage)

        // when
        val replied = CountDownLatch(1)
        port.signOut { replied.countDown() }

        // then
        assertTrue(replied.await(5, TimeUnit.SECONDS))
        assertEquals(listOf("/auth/v1/logout?scope=local"), logoutRequests.toList())
        assertEquals(null, storage.load())
        port.shutdown()
    }

    @Test
    fun 세션이있을때_모든기기로그아웃하면_전체범위로폐기를요청하는지() {
        // given
        val storage = signedInStorage()
        val port = port(storage)

        // when
        val replied = CountDownLatch(1)
        var result: ShellResult<Unit, AuthServiceError>? = null
        port.signOutEverywhere {
            result = it
            replied.countDown()
        }

        // then
        assertTrue(replied.await(5, TimeUnit.SECONDS))
        assertEquals(listOf("/auth/v1/logout?scope=global"), logoutRequests.toList())
        assertEquals(ShellResult.Success(Unit), result)
        assertEquals(null, storage.load())
        port.shutdown()
    }

    @Test
    fun 모든기기로그아웃을서버가받지못했을때_로그아웃하면_실패로답하고세션을남기는지() {
        // given: 끊지 못하면 멈추고 이 기기의 세션은 그대로 둔다(ACC-002 규칙 4)
        logoutStatus = 500
        val storage = signedInStorage()
        val port = port(storage)

        // when
        val replied = CountDownLatch(1)
        var result: ShellResult<Unit, AuthServiceError>? = null
        port.signOutEverywhere {
            result = it
            replied.countDown()
        }

        // then
        assertTrue(replied.await(5, TimeUnit.SECONDS))
        assertEquals(ShellResult.Failure(AuthServiceError.Unreachable), result)
        assertEquals("tok-123", storage.load()?.accessToken)
        port.shutdown()
    }

    @Test
    fun 접근토큰이이미거절될때_모든기기로그아웃하면_끝난것으로보고세션을지우는지() {
        // given: supabase-js와 같이 401·403·404는 이미 끝난 세션으로 본다
        logoutStatus = 401
        val storage = signedInStorage()
        val port = port(storage)

        // when
        val replied = CountDownLatch(1)
        var result: ShellResult<Unit, AuthServiceError>? = null
        port.signOutEverywhere {
            result = it
            replied.countDown()
        }

        // then
        assertTrue(replied.await(5, TimeUnit.SECONDS))
        assertEquals(ShellResult.Success(Unit), result)
        assertEquals(null, storage.load())
        port.shutdown()
    }

    private fun signedInStorage() = InMemorySessionStorage(
        StoredSession(accessToken = "tok-123", refreshToken = "ref-1", expiresAtEpochSeconds = 2_000L),
    )

    private fun port(storage: AuthSessionStorage) = AndroidAuthPort(
        config = AuthConfig("http://127.0.0.1:${server.address.port}", "anon-key"),
        storage = storage,
        openBrowser = { true },
        nowEpochSeconds = { 1_000L },
        postToMain = { it() },
        postDelayedToMain = { _, _ -> },
    )
}
