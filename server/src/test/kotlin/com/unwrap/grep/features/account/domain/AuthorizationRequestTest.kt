package com.unwrap.grep.features.account.domain

import kotlin.test.Test
import kotlin.test.assertEquals

class AuthorizationRequestTest {
	private val client = OAuthClient("client-1", "Claude Code", emptyList())

	@Test
	fun `돌아갈주소가https일때_돌아갈곳을보면_경로와포트를뺀소문자호스트인지`() {
		// given
		val request = AuthorizationRequest(client, "https://Claude.AI:8443/api/mcp/auth_callback?x=1", "challenge", null)

		// when
		val host = request.returnHost

		// then
		assertEquals("claude.ai", host)
	}

	@Test
	fun `돌아갈주소가이기기일때_돌아갈곳을보면_localhost인지`() {
		// given: 이 기기에서만 열리는 주소(RFC 8252 7.3)
		val request = AuthorizationRequest(client, "http://localhost:53124/callback", "challenge", null)

		// when
		val host = request.returnHost

		// then
		assertEquals("localhost", host)
	}
}
