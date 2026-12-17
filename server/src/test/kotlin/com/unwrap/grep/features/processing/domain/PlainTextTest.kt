package com.unwrap.grep.features.processing.domain

import kotlin.test.Test
import kotlin.test.assertEquals

/** 글 링크의 문자 인코딩(ARC-006 값). 헤더가 밝힌 것, 없으면 UTF-8, UTF-8로 읽을 수 없으면 EUC-KR(CP949). */
class PlainTextTest {
	private val text = "카드 결제 안내\n똠방각하 햏"

	@Test
	fun `헤더가문자인코딩을밝혔을때_읽으면_헤더의인코딩으로읽는지`() {
		// given
		val bytes = "카드 결제 안내".toByteArray(charset("EUC-KR"))

		// when
		val read = PlainText.decode(bytes, headerCharset = "euc-kr")

		// then
		assertEquals("카드 결제 안내", read)
	}

	@Test
	fun `헤더에문자인코딩이없고UTF8글일때_읽으면_UTF8로읽는지`() {
		// given
		val bytes = text.toByteArray(Charsets.UTF_8)

		// when
		val read = PlainText.decode(bytes, headerCharset = null)

		// then
		assertEquals(text, read)
	}

	@Test
	fun `헤더에문자인코딩이없고CP949글일때_읽으면_CP949로읽는지`() {
		// given: `똠`·`햏`은 EUC-KR에 없고 CP949(윈도우 메모장 기본)에만 있다
		val bytes = text.toByteArray(charset("x-windows-949"))

		// when
		val read = PlainText.decode(bytes, headerCharset = null)

		// then
		assertEquals(text, read)
	}

	@Test
	fun `헤더의문자인코딩이모르는이름이고CP949글일때_읽으면_CP949로읽는지`() {
		// given
		val bytes = text.toByteArray(charset("x-windows-949"))

		// when
		val read = PlainText.decode(bytes, headerCharset = "x-none")

		// then
		assertEquals(text, read)
	}

	@Test
	fun `UTF8글이글자중간에서잘렸을때_읽으면_CP949로바꿔읽지않는지`() {
		// given: 2MB에서 자른 본문은 마지막 글자가 반쪽일 수 있다(ARC-006 값 `본문 2MB`)
		val whole = "카드 결제 안내".toByteArray(Charsets.UTF_8)
		val cut = whole.copyOf(whole.size - 1)

		// when
		val read = PlainText.decode(cut, headerCharset = null)

		// then
		assertEquals("카드 결제 안", read.dropLast(1))
	}

	@Test
	fun `CP949글이글자중간에서잘렸을때_읽으면_CP949로읽는지`() {
		// given
		val whole = "카드 결제 안내".toByteArray(charset("x-windows-949"))
		val cut = whole.copyOf(whole.size - 1)

		// when
		val read = PlainText.decode(cut, headerCharset = null)

		// then
		assertEquals("카드 결제 안", read.dropLast(1))
	}

	@Test
	fun `UTF8로도CP949로도읽을수없을때_읽으면_UTF8로읽은글을돌려주는지`() {
		// given: 0xFF는 어느 쪽에서도 글자가 아니다
		val bytes = byteArrayOf(0x41, 0xFF.toByte(), 0xFF.toByte(), 0x42)

		// when
		val read = PlainText.decode(bytes, headerCharset = null)

		// then
		assertEquals(String(bytes, Charsets.UTF_8), read)
	}
}
