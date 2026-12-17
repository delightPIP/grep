package com.unwrap.grep.core

import com.sun.net.httpserver.HttpServer
import com.unwrap.grep.generated.ShellResult
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import java.net.InetSocketAddress
import java.util.concurrent.CopyOnWriteArrayList
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicInteger

/**
 * 만료된 접근 토큰의 갱신(ACC-001 규칙 6). 서버가 갱신 토큰을 거절할 때만 세션을 지우고,
 * 일시적으로 갱신하지 못한 것이면 세션을 남긴다.
 */
class AndroidAuthPortRefreshTest {
    private lateinit var server: HttpServer
    private val serverThreads = Executors.newCachedThreadPool()
    private val refreshRequests = AtomicInteger()

    @Volatile private var refreshStatus = 200

    @Volatile private var refreshBody = """{"access_token":"new-token","refresh_token":"new-refresh","expires_in":3600}"""

    /** 0이 아니면 갱신 응답이 [releaseRefresh]를 기다린다. */
    @Volatile private var holdRefresh: CountDownLatch? = null
    private val refreshArrived = CountDownLatch(1)

    @Before
    fun startServer() {
        server = HttpServer.create(InetSocketAddress("127.0.0.1", 0), 0)
        server.executor = serverThreads
        server.createContext("/auth/v1/token") { exchange ->
            refreshRequests.incrementAndGet()
            refreshArrived.countDown()
            holdRefresh?.await(5, TimeUnit.SECONDS)
            val body = refreshBody.toByteArray()
            exchange.sendResponseHeaders(refreshStatus, body.size.toLong())
            exchange.responseBody.use { it.write(body) }
        }
        server.createContext("/auth/v1/logout") { exchange ->
            exchange.sendResponseHeaders(204, -1)
            exchange.close()
        }
        server.start()
    }

    @After
    fun stopServer() {
        server.stop(0)
        serverThreads.shutdownNow()
    }

    @Test
    fun 접근토큰이만료됐을때_갱신에성공하면_새세션을저장하고새토큰을돌려주는지() {
        // given
        val storage = expiredStorage()
        val port = port(storage)

        // when
        val token = requestToken(port)

        // then
        assertEquals("new-token", token)
        assertEquals("new-refresh", storage.load()?.refreshToken)
        port.shutdown()
    }

    @Test
    fun 접근토큰이만료됐을때_갱신토큰이거절되면_세션을지우고null을돌려주는지() {
        // given
        refreshStatus = 400
        refreshBody = """{"error_code":"refresh_token_not_found"}"""
        val storage = expiredStorage()
        val port = port(storage)

        // when
        val token = requestToken(port)

        // then
        assertEquals(null, token)
        assertEquals(null, storage.load())
        port.shutdown()
    }

    @Test
    fun 접근토큰이만료됐을때_갱신서버가일시오류이면_세션을남기고마지막토큰을돌려주는지() {
        for (status in listOf(408, 429, 500, 503)) {
            // given
            refreshStatus = status
            refreshBody = "{}"
            val storage = expiredStorage()
            val port = port(storage)

            // when
            val token = requestToken(port)

            // then
            assertEquals("status $status", "old-token", token)
            assertEquals("status $status", "old-refresh", storage.load()?.refreshToken)
            port.shutdown()
        }
    }

    @Test
    fun 접근토큰이만료됐을때_갱신응답을읽지못하면_세션을남기는지() {
        // given: 공용 와이파이 로그인 페이지처럼 200인데 토큰이 아닌 응답
        refreshBody = "<html>login</html>"
        val storage = expiredStorage()
        val port = port(storage)

        // when
        val token = requestToken(port)

        // then
        assertEquals("old-token", token)
        assertEquals("old-refresh", storage.load()?.refreshToken)
        port.shutdown()
    }

    @Test
    fun 접근토큰이만료됐을때_갱신서버에닿지못하면_세션을남기는지() {
        // given
        val storage = expiredStorage()
        val port = port(storage)
        server.stop(0)

        // when
        val token = requestToken(port)

        // then
        assertEquals("old-token", token)
        assertEquals("old-refresh", storage.load()?.refreshToken)
        port.shutdown()
    }

    @Test
    fun 갱신이진행중일때_토큰을또요청하면_갱신요청은한번만나가는지() {
        // given
        val release = CountDownLatch(1).also { holdRefresh = it }
        val port = port(expiredStorage())
        val tokens = CopyOnWriteArrayList<String?>()
        val replied = CountDownLatch(2)
        val collect: (ShellResult<String?, *>) -> Unit = {
            tokens += (it as ShellResult.Success).value
            replied.countDown()
        }

        // when
        port.accessToken(collect)
        assertTrue(refreshArrived.await(5, TimeUnit.SECONDS))
        port.accessToken(collect)
        release.countDown()

        // then
        assertTrue(replied.await(5, TimeUnit.SECONDS))
        assertEquals(1, refreshRequests.get())
        assertEquals(listOf<String?>("new-token", "new-token"), tokens.toList())
        port.shutdown()
    }

    @Test
    fun 갱신이진행중일때_로그아웃하면_갱신응답이와도세션을되살리지않는지() {
        // given
        val release = CountDownLatch(1).also { holdRefresh = it }
        val storage = expiredStorage()
        val port = port(storage)
        var token: String? = "unset"
        val replied = CountDownLatch(1)
        port.accessToken {
            token = (it as ShellResult.Success).value
            replied.countDown()
        }
        assertTrue(refreshArrived.await(5, TimeUnit.SECONDS))

        // when
        val signedOut = CountDownLatch(1)
        port.signOut { signedOut.countDown() }
        assertTrue(signedOut.await(5, TimeUnit.SECONDS))
        release.countDown()

        // then
        assertTrue(replied.await(5, TimeUnit.SECONDS))
        assertEquals(null, token)
        assertEquals(null, storage.load())
        port.shutdown()
    }

    private fun requestToken(port: AndroidAuthPort): String? {
        var token: String? = "unset"
        val replied = CountDownLatch(1)
        port.accessToken {
            token = (it as ShellResult.Success).value
            replied.countDown()
        }
        assertTrue(replied.await(15, TimeUnit.SECONDS))
        return token
    }

    private fun expiredStorage() = InMemorySessionStorage(
        StoredSession(accessToken = "old-token", refreshToken = "old-refresh", expiresAtEpochSeconds = 500L),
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
