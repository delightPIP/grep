package com.unwrap.grep.features.processing.domain

import java.nio.ByteBuffer
import java.nio.CharBuffer
import java.nio.charset.Charset
import java.nio.charset.CodingErrorAction

/** 글 링크(`text/plain`·`text/markdown`)의 바이트를 글로 읽는다(ARC-006 값 `글 링크의 문자 인코딩`). */
object PlainText {
	/** EUC-KR을 품는 윈도우 한글 인코딩(CP949). 런타임에 없으면 건너뛴다. */
	private val CP949: Charset? = runCatching { Charset.forName("x-windows-949") }.getOrNull()

	/**
	 * [headerCharset]은 응답 헤더가 밝힌 문자 인코딩 이름이다.
	 * 헤더에 없거나 모르는 이름이면 UTF-8로 읽고, UTF-8로 읽을 수 없으면 CP949로 읽는다.
	 * 글 문서에는 인코딩을 밝히는 자리가 없어 내용으로 가린다. 둘 다 아니면 UTF-8로 읽고 깨진 글자는 그대로 둔다.
	 */
	fun decode(bytes: ByteArray, headerCharset: String?): String {
		val known = headerCharset?.let { name -> runCatching { Charset.forName(name) }.getOrNull() }
		if (known != null) return String(bytes, known)
		val guessed = listOfNotNull(Charsets.UTF_8, CP949).firstOrNull { reads(bytes, it) }
		return String(bytes, guessed ?: Charsets.UTF_8)
	}

	/** 크기 상한에서 잘린 본문은 마지막 글자가 반쪽일 수 있다. 끝의 반쪽 글자는 틀린 것으로 보지 않는다. */
	private fun reads(bytes: ByteArray, charset: Charset): Boolean {
		val decoder = charset.newDecoder()
			.onMalformedInput(CodingErrorAction.REPORT)
			.onUnmappableCharacter(CodingErrorAction.REPORT)
		return !decoder.decode(ByteBuffer.wrap(bytes), CharBuffer.allocate(bytes.size), false).isError
	}
}
