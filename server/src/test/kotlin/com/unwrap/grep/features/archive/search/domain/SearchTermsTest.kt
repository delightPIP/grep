package com.unwrap.grep.features.archive.search.domain

import kotlin.test.Test
import kotlin.test.assertEquals

/** 검색어를 낱말로 읽기(명령어 설명서 3절, ARC-012 규칙 4). 따옴표로 감싼 낱말은 따옴표를 벗겨 그 낱말 자체를 찾는다. */
class SearchTermsTest {

	@Test
	fun `시점낱말을따옴표로감쌌을때_낱말로읽으면_따옴표를벗기는지`() {
		// given
		val text = "\"지난달\""

		// when
		val words = SearchTerms.words(text)

		// then
		assertEquals(listOf("지난달"), words)
	}

	@Test
	fun `따옴표낱말과보통낱말이섞였을때_낱말로읽으면_겹치는낱말을한번만두는지`() {
		// given
		val text = "결제  \"지난달\" 지난달 결제"

		// when
		val words = SearchTerms.words(text)

		// then
		assertEquals(listOf("결제", "지난달"), words)
	}

	@Test
	fun `따옴표가짝이아니거나안이비었을때_낱말로읽으면_그대로두는지`() {
		// given
		val text = "\"지난달 달\" \"\" \""

		// when
		val words = SearchTerms.words(text)

		// then
		assertEquals(listOf("\"지난달", "달\"", "\"\"", "\""), words)
	}

	@Test
	fun `찾아둔검색어가따옴표낱말일때_찾기조건으로읽으면_찾기API가받는낱말과같은지`() {
		// given: 앱은 `찾기 "지난달"`을 q="지난달"(따옴표째)로 보낸다
		val saved = "\"지난달\" #결제"

		// when
		val parsed = SearchTerms.parse(saved)

		// then
		assertEquals(SearchTerms.words("\"지난달\"") to listOf("결제"), parsed)
	}
}
