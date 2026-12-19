package com.unwrap.grep.features.archive.search.adapters.http

import com.unwrap.grep.features.archive.bundle.domain.GroupKind
import com.unwrap.grep.features.archive.bundle.domain.ItemFilter
import com.unwrap.grep.features.archive.item.adapters.http.ItemSummaryResponse
import com.unwrap.grep.features.archive.item.domain.ItemPreviews
import com.unwrap.grep.features.archive.item.domain.StoredItem
import com.unwrap.grep.features.archive.search.domain.BrowseItemsService
import com.unwrap.grep.features.archive.search.domain.SavedRange
import com.unwrap.grep.features.archive.search.domain.SavedSearchService
import com.unwrap.grep.features.archive.search.domain.SearchQuery
import com.unwrap.grep.features.archive.search.domain.SearchTerms
import com.unwrap.grep.shared.kernel.ApiProblem
import com.unwrap.grep.shared.kernel.CURRENT_USER_ID
import org.springframework.util.MultiValueMap
import org.springframework.web.bind.annotation.GetMapping
import org.springframework.web.bind.annotation.RequestAttribute
import org.springframework.web.bind.annotation.RequestParam
import org.springframework.web.bind.annotation.RestController
import java.time.Instant
import java.time.OffsetDateTime
import java.util.UUID

/** openapi `ItemPage`. [total]은 기간이 있을 때만 숫자, 없으면 null로 싣는다. */
data class ItemPageResponse(val items: List<ItemSummaryResponse>, val total: Long?, val nextCursor: String?)

/** openapi `SearchPage`. [isSavedSearch]는 같은 검색어를 찾아뒀는지(ARC-012 규칙 9, 시점은 비교하지 않음). */
data class SearchPageResponse(
	val items: List<ItemSummaryResponse>,
	val total: Long,
	val nextCursor: String?,
	val isSavedSearch: Boolean,
	val related: List<ItemSummaryResponse>,
)

/** openapi `ItemLookup`. */
data class ItemLookupResponse(val items: List<ItemSummaryResponse>, val missing: List<Long>)

/**
 * GET /items(listRecentItems), GET /items/search(searchItems), GET /items/status(getItemStatuses).
 * 쿼리 값은 문자열로 받아 직접 검사한다. 틀리면 Spring 기본 오류가 아니라 `invalid_request`로 답한다.
 * 커서는 앞 쪽 마지막 자료 번호다. 클라이언트는 뜻을 모르는 문자열로만 다룬다.
 */
@RestController
class BrowseItemsController(
	private val browse: BrowseItemsService,
	private val savedSearches: SavedSearchService,
	private val previews: ItemPreviews,
) {

	@GetMapping("/items")
	fun recent(
		@RequestAttribute(CURRENT_USER_ID) userId: UUID,
		@RequestParam(required = false) cursor: String?,
		@RequestParam(required = false) limit: String?,
		@RequestParam(required = false) from: String?,
		@RequestParam(required = false) to: String?,
		@RequestParam(required = false) kind: String?,
		@RequestParam(required = false) source: String?,
		@RequestParam(required = false) tag: String?,
	): ItemPageResponse {
		val page = browse.recent(userId, beforeNumber(cursor), pageSizeOf(limit), savedRange(from, to), filterOf(kind, source, tag))
		return ItemPageResponse(page.items.map { summary(it) }, page.total, page.nextBeforeNumber?.toString())
	}

	/** 검색어는 띄어쓰기로 낱말을 나눈다. 태그는 `#` 없이 받고 소문자로 맞춘다(ARC-002 규칙 5). */
	@GetMapping("/items/search")
	fun search(
		@RequestAttribute(CURRENT_USER_ID) userId: UUID,
		@RequestParam(required = false) q: String?,
		// 태그는 값 그대로 받는다. `List<String>`으로 받으면 값이 하나일 때 Spring이 쉼표로 쪼갠다(`1,000원` → `1`, `000원`).
		@RequestParam allParams: MultiValueMap<String, String>,
		@RequestParam(required = false) cursor: String?,
		@RequestParam(required = false) limit: String?,
		@RequestParam(required = false) from: String?,
		@RequestParam(required = false) to: String?,
	): SearchPageResponse {
		val words = q?.let(SearchTerms::words).orEmpty()
		val tags = allParams["tag"].orEmpty().map { it.trim().ifEmpty { invalid("tag must not be empty") }.lowercase() }.distinct()
		if (words.isEmpty() && tags.isEmpty()) invalid("q or tag is required")
		val page = browse.search(userId, SearchQuery(words, tags, savedRange(from, to)), beforeNumber(cursor), pageSizeOf(limit))
		return SearchPageResponse(
			items = page.hits.map { ItemSummaryResponse.of(it.item, it.matchedIn, previews.urlOf(it.item)) },
			total = page.total,
			nextCursor = page.nextBeforeNumber?.toString(),
			isSavedSearch = savedSearches.isSaved(userId, words, tags),
			related = page.related.map { summary(it) },
		)
	}

	@GetMapping("/items/status")
	fun statuses(
		@RequestAttribute(CURRENT_USER_ID) userId: UUID,
		@RequestParam(required = false) numbers: String?,
	): ItemLookupResponse {
		val parsed = numbers?.takeIf { it.isNotEmpty() }?.split(',')
			?.map { positiveLong(it) ?: invalid("numbers must be positive integers") }
			?: invalid("numbers is required")
		val lookup = browse.lookup(userId, parsed)
		return ItemLookupResponse(lookup.items.map { summary(it) }, lookup.missing)
	}

	private fun summary(item: StoredItem) = ItemSummaryResponse.of(item, previewUrl = previews.urlOf(item))

	/** 자동 묶음 하나(ARC-007). 출처는 호스트 그대로, 태그는 `#` 없이 소문자로 맞춘다(ARC-002 규칙 5). */
	private fun filterOf(kind: String?, source: String?, tag: String?) = ItemFilter(
		kind = kind?.let { GroupKind.of(it) ?: invalid("kind must be link, text, image or file") },
		source = source?.let { it.trim().ifEmpty { invalid("source must not be blank") } },
		tag = tag?.let { it.trim().ifEmpty { invalid("tag must not be blank") }.lowercase() },
	)

	private fun beforeNumber(cursor: String?): Long? = cursor?.let { positiveLong(it) ?: invalid("cursor is invalid") }

	/** RFC 3339 시각(openapi SavedFrom·SavedTo). 시간대 없는 값은 받지 않는다. */
	private fun savedRange(from: String?, to: String?): SavedRange =
		SavedRange(from?.let { instant(it, "from") }, to?.let { instant(it, "to") })

	private fun instant(value: String, name: String): Instant =
		runCatching { OffsetDateTime.parse(value).toInstant() }.getOrElse { invalid("$name must be an RFC 3339 date-time") }

	private fun positiveLong(value: String): Long? = value.toLongOrNull()?.takeIf { it >= 1 }

	private fun invalid(detail: String): Nothing = throw ApiProblem.invalidRequest(detail)
}

private const val DEFAULT_LIMIT = 10
private val LIMIT_RANGE = 1..50

/** openapi `Limit`. 없으면 10, 1..50 밖이면 `invalid_request`. */
internal fun pageSizeOf(limit: String?): Int =
	limit?.let { value ->
		value.toIntOrNull()?.takeIf { it in LIMIT_RANGE } ?: throw ApiProblem.invalidRequest("limit must be 1..50")
	} ?: DEFAULT_LIMIT
