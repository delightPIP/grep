package com.unwrap.grep.app

import com.unwrap.grep.shared.kernel.ApiErrorCode
import com.unwrap.grep.shared.kernel.ContentLimits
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
 * 글 저장과 북마크 가져오기는 내용 상한([ContentLimits])의 두 배까지 읽는다. JSON으로 싸면 따옴표·줄바꿈이 두 글자가 되어
 * 본문이 내용보다 커지기 때문이다. 내용이 상한 안인지는 읽은 뒤 서비스가 다시 본다.
 * 인증 뒤에 돈다(순서를 주지 않아 보안 필터보다 뒤다).
 */
@Component
class RequestBodyLimitFilter : OncePerRequestFilter() {

	override fun doFilterInternal(request: HttpServletRequest, response: HttpServletResponse, chain: FilterChain) {
		val limit = limitFor(request)
		val declared = request.contentLengthLong
		if (declared > limit.bytes) return reject(response, limit.code, declared)
		chain.doFilter(if (declared < 0) LimitedBodyRequest(request, limit.bytes) else request, response)
	}

	private fun limitFor(request: HttpServletRequest): Limit =
		LARGE_BODIES[request.requestURI]?.takeIf { request.method == "POST" } ?: DEFAULT

	private fun reject(response: HttpServletResponse, code: ApiErrorCode, declared: Long) {
		response.status = code.status
		response.contentType = "application/json"
		response.characterEncoding = "UTF-8"
		// code는 고정 enum 값이고 bytes는 숫자라 이스케이프할 문자가 없다.
		val bytes = if (code == ApiErrorCode.INVALID_REQUEST) "" else ""","bytes":$declared"""
		response.writer.write("""{"code":"${code.value}"$bytes}""")
	}

	private data class Limit(val bytes: Int, val code: ApiErrorCode)

	companion object {
		const val MAX_BODY_BYTES = 256 * 1024
		private const val JSON_ENVELOPE = 2
		private val DEFAULT = Limit(MAX_BODY_BYTES, ApiErrorCode.INVALID_REQUEST)
		private val LARGE_BODIES = mapOf(
			"/items" to Limit(JSON_ENVELOPE * ContentLimits.TEXT_BYTES, ApiErrorCode.TEXT_TOO_LARGE),
			"/imports" to Limit(JSON_ENVELOPE * ContentLimits.IMPORT_HTML_BYTES, ApiErrorCode.IMPORT_TOO_LARGE),
		)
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
