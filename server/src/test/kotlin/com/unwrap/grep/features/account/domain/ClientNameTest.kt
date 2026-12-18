package com.unwrap.grep.features.account.domain

import kotlin.test.Test
import kotlin.test.assertEquals

class ClientNameTest {
	@Test
	fun `이름에글방향을바꾸는문자가섞였을때_다듬으면_그문자를빼는지`() {
		// given: 오른쪽에서 왼쪽으로 덮어쓰기(U+202E)와 방향 격리(U+2066, U+2069)
		val raw = "Cl\u202Eaude\u2066 Desktop\u2069"

		// when
		val name = ClientName.clean(raw)

		// then
		assertEquals("Claude Desktop", name)
	}

	@Test
	fun `이름에폭없는문자가섞였을때_다듬으면_그문자를빼는지`() {
		// given: 폭 없는 공백(U+200B), 폭 없는 이음(U+200D), 바이트 순서 표시(U+FEFF)
		val raw = "Cla\u200Bu\u200Dde\uFEFF"

		// when
		val name = ClientName.clean(raw)

		// then
		assertEquals("Claude", name)
	}

	@Test
	fun `이름에보조평면의꼬리표문자가섞였을때_다듬으면_그문자를빼는지`() {
		// given: 보이지 않는 꼬리표 문자(U+E0041)
		val raw = "Claude" + String(Character.toChars(0xE0041))

		// when
		val name = ClientName.clean(raw)

		// then
		assertEquals("Claude", name)
	}

	@Test
	fun `이름에줄바꿈과줄구분문자가섞였을때_다듬으면_그문자를빼는지`() {
		// given: 줄 바꿈과 줄 구분(U+2028)·문단 구분(U+2029)
		val raw = "Claude\n\u2028\u2029"

		// when
		val name = ClientName.clean(raw)

		// then
		assertEquals("Claude", name)
	}

	@Test
	fun `보이는글자만있는이름일때_다듬으면_그대로두는지`() {
		// given: 한글, 띄어쓰기, 이모지
		val raw = "  그렙 도구 🦔  "

		// when
		val name = ClientName.clean(raw)

		// then
		assertEquals("그렙 도구 🦔", name)
	}

	@Test
	fun `보이는글자가하나도없는이름일때_다듬으면_기본이름을쓰는지`() {
		// given
		val raw = "\u200B\u202E"

		// when
		val name = ClientName.clean(raw)

		// then
		assertEquals("AI 도구", name)
	}

	@Test
	fun `60자를넘는이름일때_다듬으면_60자로줄이는지`() {
		// given
		val raw = "가".repeat(61)

		// when
		val name = ClientName.clean(raw)

		// then
		assertEquals("가".repeat(60), name)
	}
}
