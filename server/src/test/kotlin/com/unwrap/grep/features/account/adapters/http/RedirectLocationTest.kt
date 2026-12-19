package com.unwrap.grep.features.account.adapters.http

import java.net.URI
import java.net.URLDecoder
import kotlin.test.Test
import kotlin.test.assertEquals

/** 돌아갈 주소에 붙인 값은 받는 쪽이 풀었을 때 보낸 값 그대로여야 한다(RFC 6749 4.1.2의 `state`). */
class RedirectLocationTest {

	private fun queryOf(location: String): Map<String, String> =
		URI(location).rawQuery.split("&").associate { pair ->
			val (name, value) = pair.split("=", limit = 2)
			name to URLDecoder.decode(value, Charsets.UTF_8)
		}

	@Test
	fun `state에더하기와중괄호가있을때_돌아갈주소를만들면_받는쪽이풀어도같은값인지`() {
		// given: 표준 base64 값과 중괄호가 든 값
		val state = "a+b/c=={x} 1&2"

		// when
		val location = RedirectLocation.withParams("http://localhost:1234/cb", "code" to "abc", "state" to state, "iss" to "https://grep.example")

		// then
		assertEquals(mapOf("code" to "abc", "state" to state, "iss" to "https://grep.example"), queryOf(location))
	}

	@Test
	fun `돌아갈주소에이미쿼리가있고값하나가없을때_돌아갈주소를만들면_있던쿼리는두고없는값은빼는지`() {
		// given / when
		val location = RedirectLocation.withParams("https://claude.ai/api/callback?tenant=1", "error" to "access_denied", "state" to null)

		// then
		assertEquals("https://claude.ai/api/callback?tenant=1&error=access_denied", location)
	}
}
