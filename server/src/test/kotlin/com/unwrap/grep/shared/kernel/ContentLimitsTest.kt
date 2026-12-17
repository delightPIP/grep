package com.unwrap.grep.shared.kernel

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith

/** 글 본문·북마크 파일 크기 상한(COM-005 값). */
class ContentLimitsTest {

	@Test
	fun `상한값은_COM005값대로글2MB북마크8MB인지`() {
		assertEquals(2 * 1024 * 1024, ContentLimits.TEXT_BYTES)
		assertEquals(8 * 1024 * 1024, ContentLimits.IMPORT_HTML_BYTES)
	}

	@Test
	fun `글이2MB와같을때_검사하면_받는지`() {
		// given
		val text = "a".repeat(ContentLimits.TEXT_BYTES)

		// when & then: 던지지 않는다
		ContentLimits.requireText(text)
	}

	@Test
	fun `글이2MB를넘을때_검사하면_text_too_large와바이트수를주는지`() {
		// given
		val text = "a".repeat(ContentLimits.TEXT_BYTES + 1)

		// when
		val problem = assertFailsWith<ApiProblem> { ContentLimits.requireText(text) }

		// then
		assertEquals(ApiErrorCode.TEXT_TOO_LARGE, problem.code)
		assertEquals(ContentLimits.TEXT_BYTES + 1L, problem.bytes)
		assertEquals(413, problem.code.status)
	}

	@Test
	fun `한글이든글일때_검사하면_글자수가아니라UTF8바이트로세는지`() {
		// given: 한글은 글자당 3바이트라 글자 수로는 상한의 3분의 1을 조금 넘는다
		val text = "가".repeat(ContentLimits.TEXT_BYTES / 3 + 1)

		// when
		val problem = assertFailsWith<ApiProblem> { ContentLimits.requireText(text) }

		// then
		assertEquals((ContentLimits.TEXT_BYTES / 3 + 1) * 3L, problem.bytes)
	}

	@Test
	fun `북마크파일이8MB를넘을때_검사하면_import_too_large와바이트수를주는지`() {
		// given
		val atLimit = "a".repeat(ContentLimits.IMPORT_HTML_BYTES)
		val overLimit = atLimit + "a"

		// when
		ContentLimits.requireImportHtml(atLimit)
		val problem = assertFailsWith<ApiProblem> { ContentLimits.requireImportHtml(overLimit) }

		// then
		assertEquals(ApiErrorCode.IMPORT_TOO_LARGE, problem.code)
		assertEquals(ContentLimits.IMPORT_HTML_BYTES + 1L, problem.bytes)
	}

	@Test
	fun `그림글자가든글일때_바이트를세면_UTF8크기와같은지`() {
		// given: 1·2·3·4바이트 글자
		val text = "a é 가 😀"

		// when
		val size = ContentLimits.utf8Size(text)

		// then
		assertEquals(text.toByteArray().size.toLong(), size)
	}
}
