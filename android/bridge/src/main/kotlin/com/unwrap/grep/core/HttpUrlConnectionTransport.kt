package com.unwrap.grep.core

import android.os.Handler
import android.os.Looper
import com.unwrap.grep.generated.HTTPRequest
import com.unwrap.grep.generated.HTTPResponse
import com.unwrap.grep.generated.HTTPTransportError
import com.unwrap.grep.generated.HTTPTransportShell
import com.unwrap.grep.generated.ShellResult
import java.net.HttpURLConnection
import java.net.SocketTimeoutException
import java.net.URL
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

/**
 * core `HTTPTransport`의 셸 처리(ADR-0024). 요청을 `HttpURLConnection`으로 보내 플랫폼의 인증서·프록시 설정을 그대로 쓴다.
 * 상태 코드가 오류여도 응답으로 돌려주고, 응답을 받지 못했을 때만 `timedOut`·`unreachable`로 실패한다.
 * 요청은 백그라운드에서 보내고 `reply`도 그 스레드에서 부른다. 생성 스토어가 메인 스레드로 넘긴다.
 * Swift가 호출을 취소해도 요청은 끝까지 간다. 늦은 응답은 Swift 채널이 버린다(라이브러리 결정 0043).
 */
class HttpUrlConnectionTransport(
    private val baseUrl: String,
    private val executor: ExecutorService = Executors.newCachedThreadPool(),
) : HTTPTransportShell {
    override fun send(request: HTTPRequest, reply: (ShellResult<HTTPResponse, HTTPTransportError>) -> Unit) {
        executor.submit {
            reply(
                runCatching { send(request) }.fold(
                    onSuccess = { ShellResult.Success(it) },
                    onFailure = { error ->
                        ShellResult.Failure(if (error is SocketTimeoutException) HTTPTransportError.TimedOut else HTTPTransportError.Unreachable)
                    },
                ),
            )
        }
    }

    fun shutdown() {
        executor.shutdownNow()
    }

    private fun send(request: HTTPRequest): HTTPResponse {
        val connection = URL(baseUrl.trimEnd('/') + request.path).openConnection() as HttpURLConnection
        try {
            connection.requestMethod = request.method.rawValue
            connection.connectTimeout = TIMEOUT_MILLIS
            connection.readTimeout = TIMEOUT_MILLIS
            request.headers.forEach { (name, value) -> connection.setRequestProperty(name, value) }
            val body = request.body
            if (!body.isNullOrEmpty()) {
                connection.doOutput = true
                connection.outputStream.use { it.write(body.toByteArray(Charsets.UTF_8)) }
            }
            val status = connection.responseCode
            val stream = if (status in 200..299) connection.inputStream else connection.errorStream
            val bytes = stream?.use { it.readBytes() } ?: ByteArray(0)
            return HTTPResponse(status = status, body = bytes.map { it.toUByte() })
        } finally {
            connection.disconnect()
        }
    }

    private companion object {
        const val TIMEOUT_MILLIS = 10_000
    }
}

internal fun defaultMainPoster(): (() -> Unit) -> Unit {
    val main = Handler(Looper.getMainLooper())
    return { block -> main.post(block) }
}
