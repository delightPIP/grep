package com.unwrap.grep.features.archive.trash.domain

import com.unwrap.grep.features.archive.item.domain.ObjectStorage
import com.unwrap.grep.features.archive.item.domain.StoredItem
import com.unwrap.grep.shared.kernel.ApiErrorCode
import com.unwrap.grep.shared.kernel.ApiProblem
import org.slf4j.LoggerFactory
import org.springframework.transaction.support.TransactionTemplate
import java.time.Clock
import java.time.Duration
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.temporal.ChronoUnit
import java.util.UUID

/** 번호와 보이는 제목. openapi `ItemRefList`의 한 줄. */
data class ItemRef(val number: Long, val title: String)

/** 휴지통 목록의 위치. 지운 시각 최신순, 같은 시각이면 번호 큰 순. */
data class TrashCursor(val trashedAt: Instant, val number: Long)

data class TrashedItem(val item: StoredItem, val trashedAt: Instant)

data class TrashEntry(val item: StoredItem, val trashedAt: Instant, val daysLeft: Int)

data class TrashPage(val entries: List<TrashEntry>, val total: Long, val next: TrashCursor?)

interface TrashRepository {
	/** [numbers] 중 [inTrash] 상태인 내 자료. [notBefore]가 있으면 그 시각 이후에 지운 자료만 본다. */
	fun findRefsForUpdate(userId: UUID, numbers: Collection<Long>, inTrash: Boolean, notBefore: Instant? = null): List<ItemRef>

	/** [trashedAt]이 null이면 휴지통에서 꺼낸다. */
	fun setTrashedAt(userId: UUID, numbers: Collection<Long>, trashedAt: Instant?)

	/**
	 * 휴지통 밖 [numbers] 중 처리가 끝나지 않은 채 작업이 사라진 자료를 `received`로 되돌리고 작업을 다시 넣는다(ARC-005 규칙 11).
	 * 처리가 끝난 자료(`ready`·`blocked`·`failed`)와, 기다리거나 도는 작업이 남은 자료는 그대로 둔다.
	 */
	fun requeueUnprocessed(userId: UUID, numbers: Collection<Long>)

	/** 휴지통 자료를 [TrashCursor] 순서로 [limit]건. [notBefore] 이후에 지운 자료만 본다. */
	fun findTrashed(userId: UUID, after: TrashCursor?, limit: Int, notBefore: Instant): List<TrashedItem>

	fun countTrashed(userId: UUID, notBefore: Instant): Long

	/** 그 사용자의 휴지통 자료를 영구 삭제하고, 지운 자료의 파일 원본 경로(링크·글은 null)를 준다. */
	fun deleteTrashed(userId: UUID): List<String?>

	/** 모든 사용자의 자료 중 [boundary] 전에 휴지통에 들어간 것을 영구 삭제한다. 원본 경로를 준다. */
	fun deleteTrashedBefore(boundary: Instant): List<String?>

	/** 저장소에서 지우지 못한 원본 경로를 남긴다(V9). 이미 있으면 그대로 둔다. */
	fun recordOrphans(objectPaths: Collection<String>)

	/** 남은 원본 경로를 오래된 순으로 [limit]개. */
	fun findOrphans(limit: Int): List<String>

	fun forgetOrphan(objectPath: String)

	/** [before] 전에 만들고 저장에 쓰이지 않은 업로드 자리를 지우고 객체 경로를 준다(U18-A-08). */
	fun deleteStaleUploads(before: Instant): List<String>
}

/**
 * 휴지통(ARC-008). 같은 번호는 처음 것만 쓴다(ARC-001 값).
 * 번호 하나라도 맞지 않으면 아무것도 바꾸지 않고 `not_found`(ARC-001 규칙 10). 남의 자료는 없는 번호와 같다(COM-006).
 */
class TrashService(
	private val trash: TrashRepository,
	private val storage: ObjectStorage,
	private val transaction: TransactionTemplate,
	private val clock: Clock,
) {

	/** `버리기`(규칙 1). */
	fun moveToTrash(userId: UUID, numbers: List<Long>): List<ItemRef> = change(userId, numbers, fromTrash = false)

	/** `되살리기`(규칙 4). 번호는 그대로다. 처리가 끝나기 전에 버렸던 자료는 처리를 다시 건다(ARC-005 규칙 11). */
	fun restore(userId: UUID, numbers: List<Long>): List<ItemRef> = change(userId, numbers, fromTrash = true)

	/** `휴지통`(규칙 5·10). 한 건 더 읽어 다음 쪽이 있는지 안다. 30일 경계를 넘긴 자료는 제외한다. */
	fun list(userId: UUID, after: TrashCursor?, limit: Int): TrashPage {
		val boundary = expiryBoundary()
		val rows = trash.findTrashed(userId, after, limit + 1, boundary)
		val page = rows.take(limit)
		val today = LocalDate.ofInstant(clock.instant(), KOREA)
		return TrashPage(
			entries = page.map { TrashEntry(it.item, it.trashedAt, daysLeft(it.trashedAt, today)) },
			total = trash.countTrashed(userId, boundary),
			next = if (rows.size > limit) page.last().let { TrashCursor(it.trashedAt, it.item.number) } else null,
		)
	}

	/** `휴지통 비우기`(규칙 6). 영구 삭제한 건수를 준다. 번호는 다시 쓰지 않는다(규칙 9). */
	fun empty(userId: UUID): Int {
		val objectPaths = transaction.execute { trash.deleteTrashed(userId) }!!
		deleteOriginals(objectPaths)
		return objectPaths.size
	}

	/**
	 * 휴지통에 들어간 지 30일이 지난 자료를 영구 삭제한다(규칙 7). 지운 건수를 준다.
	 * 지운 날(한국 날짜)이 0일째이고 30일째까지 남긴다. 31일째 00시(한국 시간) 전에 지운 것이 대상이다.
	 */
	fun purgeExpired(): Int {
		val boundary = expiryBoundary()
		val objectPaths = transaction.execute { trash.deleteTrashedBefore(boundary) }!!
		deleteOriginals(objectPaths)
		val staleUploads = transaction.execute { trash.deleteStaleUploads(clock.instant().minus(STALE_UPLOAD_AGE)) }!!
		deleteOriginals(staleUploads)
		retryOrphans()
		return objectPaths.size
	}

	private fun expiryBoundary(): Instant =
		LocalDate.ofInstant(clock.instant(), KOREA).minusDays(KEEP_DAYS).atStartOfDay(KOREA).toInstant()

	/** 전에 지우지 못한 원본을 다시 지운다. 또 실패하면 남겨 두고 다음 날 다시 한다. */
	private fun retryOrphans() {
		trash.findOrphans(ORPHAN_BATCH).forEach { path ->
			runCatching { storage.delete(path) }
				.onSuccess { trash.forgetOrphan(path) }
				.onFailure { log.warn("남은 원본 다시 삭제 실패: {}", path, it) }
		}
	}

	private fun change(userId: UUID, numbers: List<Long>, fromTrash: Boolean): List<ItemRef> {
		val ordered = numbers.distinct()
		val notBefore = if (fromTrash) expiryBoundary() else null
		return transaction.execute {
			val found = trash.findRefsForUpdate(userId, ordered, inTrash = fromTrash, notBefore = notBefore).associateBy { it.number }
			val missing = ordered.filterNot { it in found }
			if (missing.isNotEmpty()) throw ApiProblem(ApiErrorCode.NOT_FOUND, numbers = missing)
			trash.setTrashedAt(userId, ordered, if (fromTrash) null else clock.instant())
			if (fromTrash) trash.requeueUnprocessed(userId, ordered)
			ordered.map { found.getValue(it) }
		}!!
	}

	/**
	 * 행은 이미 지웠으므로 원본 하나를 못 지워도 다음 원본으로 넘어간다.
	 * 못 지운 원본은 경로를 남겨 30일 삭제 작업이 다시 지운다(ARC-008, V9).
	 */
	private fun deleteOriginals(objectPaths: List<String?>) {
		val failed = objectPaths.filterNotNull().filter { path ->
			runCatching { storage.delete(path) }
				.onFailure { log.warn("휴지통 원본 삭제 실패: {}", path, it) }
				.isFailure
		}
		if (failed.isNotEmpty()) trash.recordOrphans(failed)
	}

	/** 30일째(ARC-008 값)까지 되살릴 수 있다. 지운 날이 30일 남음, 30일째가 0일 남음. */
	private fun daysLeft(trashedAt: Instant, today: LocalDate): Int {
		val elapsed = ChronoUnit.DAYS.between(LocalDate.ofInstant(trashedAt, KOREA), today)
		return (KEEP_DAYS - elapsed).coerceAtLeast(0).toInt()
	}

	private companion object {
		const val KEEP_DAYS = 30L

		/** 하루에 다시 지워 보는 남은 원본 수. 무료 저장소 호출을 한 번에 몰지 않는다. */
		const val ORPHAN_BATCH = 100
		val STALE_UPLOAD_AGE: Duration = Duration.ofHours(1)
		val KOREA: ZoneId = ZoneId.of("Asia/Seoul")
		val log = LoggerFactory.getLogger(TrashService::class.java)
	}
}
