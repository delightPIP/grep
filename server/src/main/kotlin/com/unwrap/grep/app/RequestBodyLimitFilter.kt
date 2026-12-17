package com.unwrap.grep.app

import com.unwrap.grep.shared.kernel.ApiErrorCode
import jakarta.servlet.FilterChain
import jakarta.servlet.ReadListener
import jakarta.servlet.ServletInputStream
import jakarta.servlet.http.HttpServletRequest
import jakarta.servlet.http.HttpServletRequestWrapper
import jakarta.servlet.http.HttpServletResponse
import org.springframework.stereotype.Component
import org.springframework.web.filter.OncePerRequestFilter
import java.io.BufferedReader
import java.io.IOException
import java.io.InputStreamReader

/**
 * 요청 본문 크기 상한(COM-005 값). 상한이 없으면 큰 본문 하나가 무료 인스턴스의 메모리를 다 쓴다.
 * `Content-Length`가 상한을 넘으면 본문을 읽지 않고 `invalid_request`로 답한다.
 * 길이를 밝히지 않은 본문은 상한까지만 읽히게 하고, 넘으면 읽기가 실패해 같은 `invalid_request`가 된다([ApiErrorHandler]).
 * 인증 뒤에 돈다(순서를 주지 않아 보안 필터보다 뒤다).
 */
@Component
class RequestBodyLimitFilter : OncePerRequestFilter() {

	override fun doFilterInternal(request: HttpServletRequest, response: HttpServletResponse, chain: FilterChain) {
		if (isExempt(request)) return chain.doFilter(request, response)
		val declared = request.contentLengthLong
		if (declared > MAX_BODY_BYTES) return reject(response)
		chain.doFilter(if (declared < 0) LimitedBodyRequest(request, MAX_BODY_BYTES) else request, response)
	}

	// shortcut: 글 저장과 북마크 가져오기는 본문이 커서 이 상한을 쓰지 못한다. 두 경로의 상한 값이 정해지면 여기서 같이 건다(#404).
	private fun isExempt(request: HttpServletRequest): Boolean =
		request.method == "POST" && request.requestURI in LARGE_BODY_PATHS

	private fun reject(response: HttpServletResponse) {
		val code = ApiErrorCode.INVALID_REQUEST
		response.status = code.status
		response.contentType = "application/json"
		response.characterEncoding = "UTF-8"
		// code는 고정 enum 값이라 이스케이프할 문자가 없다.
		response.writer.write("""{"code":"${code.value}"}""")
	}

	companion object {
		const val MAX_BODY_BYTES = 256 * 1024
		private val LARGE_BODY_PATHS = setOf("/items", "/imports")
	}
}

private class LimitedBodyRequest(request: HttpServletRequest, private val limit: Int) : HttpServletRequestWrapper(request) {
	private val limited: ServletInputStream by lazy { LimitedStream(super.getInputStream(), limit) }

	override fun getInputStream(): ServletInputStream = limited

	override fun getReader(): BufferedReader = BufferedReader(InputStreamReader(limited, characterEncoding ?: "UTF-8"))
}

/** [limit]바이트를 넘겨 읽으면 [IOException]을 던진다. */
private class LimitedStream(private val source: ServletInputStream, private val limit: Int) : ServletInputStream() {
	private var count = 0L

	override fun read(): Int = source.read().also { if (it >= 0) counted(1) }

	override fun read(buffer: ByteArray, offset: Int, length: Int): Int =
		source.read(buffer, offset, length).also { if (it > 0) counted(it) }

	private fun counted(read: Int) {
		count += read
		if (count > limit) throw IOException("request body is over $limit bytes")
	}

	override fun isFinished(): Boolean = source.isFinished

	override fun isReady(): Boolean = source.isReady

	override fun setReadListener(listener: ReadListener?) = source.setReadListener(listener)
}
