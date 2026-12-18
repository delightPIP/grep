package com.unwrap.grep.features.account.adapters.http

import kotlin.test.Test
import kotlin.test.assertTrue

class ConsentPagesTest {
	@Test
	fun `승인화면을그릴때_돌아갈곳을주면_도구이름줄다음에호스트를보이는지`() {
		// given: ARC-009 규칙 9
		val client = "Claude Code"
		val returnHost = "claude.ai"

		// when
		val page = ConsentPages.consent(client, "same@example.com(Google)", "request-1", returnHost)

		// then
		val firstLine = page.indexOf("Claude Code가 그렙 계정 same@example.com(Google)에 연결하려고 함")
		val hostLine = page.indexOf("<p class=\"line\">  돌아갈 곳: claude.ai</p>")
		val scopeLine = page.indexOf("이 도구는 보관함 전체를 검색하고 읽을 수 있음")
		assertTrue(firstLine in 0 until hostLine && hostLine < scopeLine)
	}
}
