package com.unwrap.grep.features.archive.trash.adapters.postgres

import com.unwrap.grep.features.archive.item.adapters.postgres.ITEM_ROW
import com.unwrap.grep.features.archive.item.adapters.postgres.SUMMARY_COLUMNS
import com.unwrap.grep.features.archive.trash.domain.ItemRef
import com.unwrap.grep.features.archive.trash.domain.TrashCursor
import com.unwrap.grep.features.archive.trash.domain.TrashRepository
import com.unwrap.grep.features.archive.trash.domain.TrashedItem
import org.springframework.jdbc.core.simple.JdbcClient
import org.springframework.stereotype.Repository
import java.sql.Types
import java.time.Instant
import java.time.OffsetDateTime
import java.time.ZoneOffset
import java.util.UUID

/**
 * 휴지통(ARC-008). V2 `items.deleted_at`이 NULL이 아니면 휴지통이다. 사용자 요청 쿼리는 user_id로 거른다(COM-006).
 * 영구 삭제는 행을 지운다. item_jobs는 ON DELETE CASCADE로, 요약·태그·검색 색인·중복 판정 값은 같은 행이라 함께 사라진다.
 */
@Repository
class JdbcTrashRepository(private val jdbc: JdbcClient) : TrashRepository {

	override fun findRefsForUpdate(userId: UUID, numbers: Collection<Long>, inTrash: Boolean, notBefore: Instant?): List<ItemRef> =
		jdbc.sql(
			"""
			SELECT number, COALESCE(user_title, title) AS title FROM items
			WHERE user_id = :userId AND number = ANY(:numbers) AND (deleted_at IS NOT NULL) = :inTrash
			  AND (CAST(:notBefore AS timestamptz) IS NULL OR deleted_at >= CAST(:notBefore AS timestamptz))
			FOR UPDATE
			""".trimIndent(),
		)
			.param("userId", userId)
			.param("numbers", numbers.toLongArray())
			.param("inTrash", inTrash)
			.param("notBefore", notBefore?.utc())
			.query { rs, _ -> ItemRef(rs.getLong("number"), rs.getString("title")) }
			.list()

	override fun setTrashedAt(userId: UUID, numbers: Collection<Long>, trashedAt: Instant?) {
		jdbc.sql(
			"UPDATE items SET deleted_at = CAST(:trashedAt AS timestamptz) WHERE user_id = :userId AND number = ANY(:numbers)",
		)
			.param("trashedAt", trashedAt?.utc())
			.param("userId", userId)
			.param("numbers", numbers.toLongArray())
			.update()
	}

	/**
	 * [findRefsForUpdate]가 자료 행을 잠근 트랜잭션 안에서 부른다. 워커도 작업을 끝낼 때 같은 행을 잠그므로(JdbcProcessingQueue)
	 * 남은 작업이 있으면 그 작업이 이어서 처리한다. 우선순위는 앞 작업의 것을 잇는다(가져온 자료는 낮음, ADR-BCK-017).
	 */
	override fun requeueUnprocessed(userId: UUID, numbers: Collection<Long>) {
		jdbc.sql(
			"""
			WITH stopped AS (
				UPDATE items i SET status = 'received', updated_at = now()
				WHERE i.user_id = :userId AND i.number = ANY(:numbers) AND i.deleted_at IS NULL
				  AND i.status IN ('received', 'processing')
				  AND NOT EXISTS (SELECT 1 FROM item_jobs a WHERE a.item_id = i.id AND a.status IN ('queued', 'running'))
				RETURNING i.id
			)
			INSERT INTO item_jobs (item_id, priority)
			SELECT s.id, COALESCE((SELECT p.priority FROM item_jobs p WHERE p.item_id = s.id ORDER BY p.id DESC LIMIT 1), 0)
			FROM stopped s
			""".trimIndent(),
		)
			.param("userId", userId)
			.param("numbers", numbers.toLongArray())
			.update()
	}

	override fun findTrashed(userId: UUID, after: TrashCursor?, limit: Int, notBefore: Instant): List<TrashedItem> =
		jdbc.sql(
			"""
			SELECT $SUMMARY_COLUMNS FROM items
			WHERE user_id = :userId AND deleted_at IS NOT NULL AND deleted_at >= :notBefore
			  AND (CAST(:afterAt AS timestamptz) IS NULL
			       OR (deleted_at, number) < (CAST(:afterAt AS timestamptz), CAST(:afterNumber AS bigint)))
			ORDER BY deleted_at DESC, number DESC
			LIMIT :limit
			""".trimIndent(),
		)
			.param("userId", userId)
			.param("notBefore", notBefore.utc())
			.param("afterAt", after?.trashedAt?.utc())
			.param("afterNumber", after?.number, Types.BIGINT)
			.param("limit", limit)
			.query { rs, rowNum ->
				TrashedItem(
					item = ITEM_ROW.mapRow(rs, rowNum)!!,
					trashedAt = rs.getObject("deleted_at", OffsetDateTime::class.java).toInstant(),
				)
			}
			.list()

	override fun countTrashed(userId: UUID, notBefore: Instant): Long =
		jdbc.sql("SELECT count(*) FROM items WHERE user_id = :userId AND deleted_at IS NOT NULL AND deleted_at >= :notBefore")
			.param("userId", userId)
			.param("notBefore", notBefore.utc())
			.query(Long::class.java)
			.single()

	override fun deleteTrashed(userId: UUID): List<String?> =
		jdbc.sql(purgeSql("user_id = :userId AND deleted_at IS NOT NULL"))
			.param("userId", userId)
			.query { rs, _ -> rs.getString("object_path") }
			.list()

	/** 예약 작업이 모든 사용자를 한 번에 훑는다. `items_trashed_idx`(V3)를 탄다. */
	override fun deleteTrashedBefore(boundary: Instant): List<String?> =
		jdbc.sql(purgeSql("deleted_at < :boundary"))
			.param("boundary", boundary.utc())
			.query { rs, _ -> rs.getString("object_path") }
			.list()

	override fun recordOrphans(objectPaths: Collection<String>) {
		jdbc.sql("INSERT INTO orphan_objects (object_path) SELECT unnest(:paths) ON CONFLICT DO NOTHING")
			.param("paths", objectPaths.toTypedArray())
			.update()
	}

	override fun findOrphans(limit: Int): List<String> =
		jdbc.sql("SELECT object_path FROM orphan_objects ORDER BY failed_at LIMIT :limit")
			.param("limit", limit)
			.query { rs, _ -> rs.getString("object_path") }
			.list()

	override fun forgetOrphan(objectPath: String) {
		jdbc.sql("DELETE FROM orphan_objects WHERE object_path = :path").param("path", objectPath).update()
	}

	override fun deleteStaleUploads(before: Instant): List<String> =
		jdbc.sql("DELETE FROM uploads WHERE consumed_at IS NULL AND created_at < :before RETURNING object_path")
			.param("before", before.utc())
			.query { rs, _ -> rs.getString("object_path") }
			.list()

	/**
	 * [condition]에 맞는 자료를 지우고, 그 자료가 들어 있던 묶음마다 `purged_count`를 올린다(V8, ARC-003 규칙 10).
	 * 한 문장 안의 CTE는 같은 스냅숏을 보므로 CASCADE로 지워지기 전의 bundle_items로 센다.
	 */
	private fun purgeSql(condition: String): String =
		"""
		WITH gone AS (
			DELETE FROM items WHERE $condition RETURNING id, object_path
		), bumped AS (
			UPDATE bundles b SET purged_count = b.purged_count + c.n
			FROM (SELECT bi.bundle_id, count(*)::int AS n FROM bundle_items bi JOIN gone g ON g.id = bi.item_id GROUP BY bi.bundle_id) c
			WHERE b.id = c.bundle_id
		), unloaded AS (
			-- 지운 파일의 올림 기록(파일 이름·크기)도 남기지 않는다.
			DELETE FROM uploads u USING gone g WHERE u.object_path = g.object_path
		)
		SELECT object_path FROM gone
		""".trimIndent()

	private fun Instant.utc(): OffsetDateTime = OffsetDateTime.ofInstant(this, ZoneOffset.UTC)
}
