package com.unwrap.grep.features.account.domain

/** AI 도구가 등록하며 준 이름. 승인 화면과 연결 목록에 그대로 보인다(ARC-009 규칙 9). */
object ClientName {
	const val DEFAULT = "AI 도구"
	const val MAX_CHARS = 60

	/**
	 * 눈에 보이지 않는 문자(제어, 글 방향·모양을 바꾸는 서식, 줄·문단 구분)를 빼고 줄인다.
	 * 보이는 것과 다른 이름을 등록하지 못하게 한다. 화면에 넣을 때는 HTML 이스케이프한다.
	 */
	fun clean(raw: String?): String {
		val visible = StringBuilder()
		raw.orEmpty().codePoints().filter { Character.getType(it) !in INVISIBLE_TYPES }.forEach { visible.appendCodePoint(it) }
		return visible.trim().take(MAX_CHARS).toString().ifEmpty { DEFAULT }
	}

	private val INVISIBLE_TYPES = setOf(
		Character.CONTROL.toInt(),
		Character.FORMAT.toInt(),
		Character.LINE_SEPARATOR.toInt(),
		Character.PARAGRAPH_SEPARATOR.toInt(),
	)
}
