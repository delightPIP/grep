package com.unwrap.grep.shared.kernel

/**
 * 글 본문과 북마크 파일의 크기 상한(COM-005 값). UTF-8 바이트로 센다.
 * 넘으면 저장·가져오기를 시작하지 않고 바이트 수와 함께 413으로 답한다.
 */
object ContentLimits {
	const val TEXT_BYTES = 2 * 1024 * 1024
	const val IMPORT_HTML_BYTES = 8 * 1024 * 1024

	fun requireText(text: String) = require(text, TEXT_BYTES, ApiErrorCode.TEXT_TOO_LARGE)

	fun requireImportHtml(html: String) = require(html, IMPORT_HTML_BYTES, ApiErrorCode.IMPORT_TOO_LARGE)

	private fun require(content: String, limit: Int, code: ApiErrorCode) {
		// 글자당 최대 3바이트(대리 쌍은 둘이 4바이트)라 길이가 3분의 1 안이면 세지 않아도 된다.
		if (content.length <= limit / MAX_BYTES_PER_CHAR) return
		val bytes = utf8Size(content)
		if (bytes > limit) throw ApiProblem(code, bytes = bytes)
	}

	/** 바이트 배열을 만들지 않고 UTF-8 크기를 센다. */
	fun utf8Size(text: String): Long {
		var bytes = 0L
		var index = 0
		while (index < text.length) {
			val char = text[index]
			val isPair = char.isHighSurrogate() && index + 1 < text.length && text[index + 1].isLowSurrogate()
			bytes += when {
				isPair -> 4
				char.code < 0x80 -> 1
				char.code < 0x800 -> 2
				else -> 3
			}
			index += if (isPair) 2 else 1
		}
		return bytes
	}

	private const val MAX_BYTES_PER_CHAR = 3
}
