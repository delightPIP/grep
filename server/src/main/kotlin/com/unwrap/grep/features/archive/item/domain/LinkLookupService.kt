package com.unwrap.grep.features.archive.item.domain

import com.unwrap.grep.shared.kernel.ApiProblem
import java.util.UUID

/**
 * 이미 저장한 링크 찾기(COM-003 규칙 5). 같은 링크인지는 저장과 같은 COM-001 정규화 주소로 본다.
 * 휴지통에 있는 자료는 저장한 것으로 보지 않는다. 사용자 눈에는 지운 자료라 다시 물어 담게 한다(2026-11-29 결정).
 */
class LinkLookupService(private val items: ItemRepository) {
	/** 휴지통 밖에 같은 링크가 있으면 그 자료 번호, 없으면 null. http(s) 링크가 아니면 invalid_request. */
	fun findSaved(userId: UUID, link: String): Long? {
		val normalized = LinkNormalizer.normalize(link)
			?: throw ApiProblem.invalidRequest("link must be an http(s) URL with a host")
		return items.findByNormalizedUrl(userId, normalized.value)?.takeUnless { it.inTrash }?.number
	}
}
