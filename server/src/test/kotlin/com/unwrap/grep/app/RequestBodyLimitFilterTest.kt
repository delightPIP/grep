package com.unwrap.grep.app

import jakarta.servlet.http.HttpServletRequest
import com.unwrap.grep.shared.kernel.ContentLimits
import org.assertj.core.api.Assertions.assertThat
import org.assertj.core.api.Assertions.assertThatThrownBy
import org.junit.jupiter.api.Test
import org.springframework.mock.web.MockFilterChain
import org.springframework.mock.web.MockHttpServletRequest
import org.springframework.mock.web.MockHttpServletResponse
import java.io.IOException

/** 요청 본문 크기 상한(COM-005 값). */
class RequestBodyLimitFilterTest {
	private val filter = RequestBodyLimitFilter()
	private val limit = RequestBodyLimitFilter.MAX_BODY_BYTES

	/** `Content-Length`를 밝힌 요청. 본문은 싣지 않는다(필터는 길이만 본다). */
	private fun declared(method: String, path: String, length: Int) = object : MockHttpServletRequest(method, path) {
		override fun getContentLengthLong(): Long = length.toLong()
	}

	/** 길이를 밝히지 않은 요청(chunked). */
	private fun streamed(path: String, body: ByteArray) = object : MockHttpServletRequest("POST", path) {
		init {
			setContent(body)
		}

		override fun getContentLengthLong(): Long = -1
	}

	@Test
	fun `상한값은_COM005값256KB인지`() {
		assertThat(RequestBodyLimitFilter.MAX_BODY_BYTES).isEqualTo(256 * 1024)
	}

	@Test
	fun `본문길이가상한을넘을때_처리하면_컨트롤러에넘기지않고400을돌려주는지`() {
		// given
		val response = MockHttpServletResponse()
		val chain = MockFilterChain()

		// when
		filter.doFilter(declared("POST", "/mcp", limit + 1), response, chain)

		// then
		assertThat(chain.request).isNull()
		assertThat(response.status).isEqualTo(400)
		assertThat(response.contentAsString).isEqualTo("""{"code":"invalid_request"}""")
	}

	@Test
	fun `본문길이가상한과같을때_처리하면_그대로넘기는지`() {
		// given
		val response = MockHttpServletResponse()
		val chain = MockFilterChain()

		// when
		filter.doFilter(declared("POST", "/events", limit), response, chain)

		// then
		assertThat(chain.request).isNotNull()
		assertThat(response.status).isEqualTo(200)
	}

	@Test
	fun `길이를밝히지않은본문이상한을넘을때_읽으면_상한에서끊는지`() {
		// given
		val chain = MockFilterChain()
		filter.doFilter(streamed("/mcp", ByteArray(limit + 1)), MockHttpServletResponse(), chain)
		val passed = chain.request as HttpServletRequest

		// when & then
		assertThatThrownBy { passed.inputStream.readAllBytes() }.isInstanceOf(IOException::class.java)
	}

	@Test
	fun `길이를밝히지않은본문이상한안일때_읽으면_전부읽히는지`() {
		// given
		val chain = MockFilterChain()
		filter.doFilter(streamed("/mcp", ByteArray(limit) { 'a'.code.toByte() }), MockHttpServletResponse(), chain)
		val passed = chain.request as HttpServletRequest

		// when
		val read = passed.inputStream.readAllBytes()

		// then
		assertThat(read).hasSize(limit)
	}

	@Test
	fun `글저장과북마크가져오기일때_큰본문을보내도_이필터는막지않는지`() {
		for (path in listOf("/items", "/imports")) {
			// given
			val response = MockHttpServletResponse()
			val chain = MockFilterChain()

			// when
			filter.doFilter(declared("POST", path, limit + 1), response, chain)

			// then
			assertThat(chain.request).describedAs(path).isNotNull()
			assertThat(response.status).describedAs(path).isEqualTo(200)
		}
	}

	@Test
	fun `글저장본문이글상한의두배를넘을때_처리하면_읽지않고text_too_large로답하는지`() {
		// given: JSON으로 싸면 글보다 커지므로 본문은 글 상한(2MB)의 두 배까지 읽는다
		val envelope = 2 * ContentLimits.TEXT_BYTES
		val response = MockHttpServletResponse()
		val chain = MockFilterChain()

		// when
		filter.doFilter(declared("POST", "/items", envelope + 1), response, chain)

		// then
		assertThat(chain.request).isNull()
		assertThat(response.status).isEqualTo(413)
		assertThat(response.contentAsString).isEqualTo("""{"code":"text_too_large","bytes":${envelope + 1}}""")
	}

	@Test
	fun `북마크가져오기본문이북마크상한의두배를넘을때_처리하면_읽지않고import_too_large로답하는지`() {
		// given
		val envelope = 2 * ContentLimits.IMPORT_HTML_BYTES
		val response = MockHttpServletResponse()
		val chain = MockFilterChain()

		// when
		filter.doFilter(declared("POST", "/imports", envelope + 1), response, chain)

		// then
		assertThat(chain.request).isNull()
		assertThat(response.status).isEqualTo(413)
		assertThat(response.contentAsString).isEqualTo("""{"code":"import_too_large","bytes":${envelope + 1}}""")
	}

	@Test
	fun `글저장본문이글상한의두배와같을때_처리하면_넘기는지`() {
		// given
		val response = MockHttpServletResponse()
		val chain = MockFilterChain()

		// when
		filter.doFilter(declared("POST", "/items", 2 * ContentLimits.TEXT_BYTES), response, chain)

		// then
		assertThat(chain.request).isNotNull()
	}
}
