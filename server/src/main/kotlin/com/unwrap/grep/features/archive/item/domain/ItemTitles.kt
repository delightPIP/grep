package com.unwrap.grep.features.archive.item.domain

import java.text.BreakIterator
import java.util.Locale

/** 저장 때 붙이는 제목(openapi `ItemSummary.title`, ARC-002 값). */
object ItemTitles {
	/** 붙여 넣은 글 제목 길이(자소 단위 24자, ARC-002 값). */
	const val TEXT_TITLE_MAX_CHARS = 24

	/** 가져온 제목·`고치기` 제목 상한(코드 포인트 200자, ARC-002 값). */
	const val MAX_TITLE_CHARS = 200

	/**
	 * 첫 줄, 자소(Grapheme) 단위 24자를 넘으면 앞 24자. 앞쪽 빈 줄은 건너뛰고 줄 앞뒤 공백은 지운다.
	 * 자소 단위로 세어 ZWJ 이모지·국기·분해형 한글이 중간에서 깨지지 않게 한다.
	 */
	fun forText(text: String): String {
		val firstLine = text.lineSequence().map { it.trim() }.firstOrNull { it.isNotEmpty() }.orEmpty()
		if (firstLine.isEmpty()) return ""
		val boundary = BreakIterator.getCharacterInstance(Locale.ROOT)
		boundary.setText(firstLine)
		var count = 0
		var end = boundary.first()
		while (count < TEXT_TITLE_MAX_CHARS) {
			val next = boundary.next()
			if (next == BreakIterator.DONE) return firstLine
			end = next
			count++
		}
		return firstLine.substring(0, end)
	}

	/** 코드 포인트 기준으로 [MAX_TITLE_CHARS]자에서 자른다. */
	fun truncateTitle(title: String): String {
		if (title.codePointCount(0, title.length) <= MAX_TITLE_CHARS) return title
		return title.substring(0, title.offsetByCodePoints(0, MAX_TITLE_CHARS))
	}
}
