package com.unwrap.grep.features.processing.domain

import kotlin.test.Test
import kotlin.test.assertEquals

/** PostgreSQL `text`는 NUL(U+0000)을 받지 않는다. 가져온 글에 섞여 있으면 결과를 쓰지 못한다. */
class StoredTextTest {

	@Test
	fun `글에NUL이섞여있을때_다듬으면_NUL만빠지는지`() {
		// given
		val text = "앞\u0000뒤\n둘째 줄\t\u0000"

		// when
		val cleaned = StoredText.clean(text)

		// then
		assertEquals("앞뒤\n둘째 줄\t", cleaned)
	}

	@Test
	fun `NUL이없는글일때_다듬으면_그대로인지`() {
		// given
		val text = "결제 위젯 비교\n둘째 줄"

		// when
		val cleaned = StoredText.clean(text)

		// then
		assertEquals(text, cleaned)
	}
}
