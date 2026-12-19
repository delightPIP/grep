package com.unwrap.grep.features.processing.domain

/**
 * 가져오거나 꺼낸 글을 DB에 남길 수 있게 다듬는다.
 * PostgreSQL `text`는 NUL(U+0000)을 받지 않아, 섞여 있으면 처리 결과를 쓰지 못하고 같은 자료를 거듭 다시 처리한다.
 */
object StoredText {
	private const val NUL = "\u0000"

	fun clean(text: String): String = text.replace(NUL, "")
}
