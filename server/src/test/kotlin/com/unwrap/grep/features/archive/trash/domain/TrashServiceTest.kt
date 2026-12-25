package com.unwrap.grep.features.archive.trash.domain

import com.unwrap.grep.features.archive.testing.FakeObjectStorage
import com.unwrap.grep.shared.kernel.ApiProblem
import org.springframework.transaction.support.SimpleTransactionStatus
import org.springframework.transaction.support.TransactionCallback
import org.springframework.transaction.support.TransactionTemplate
import java.time.Clock
import java.time.Instant
import java.util.UUID
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertTrue

/** 되살리기가 끝나지 않은 처리를 다시 거는지(ARC-005 규칙 11, #411 U18-A-01). SQL은 TrashApiTest가 실제 DB로 본다. */
class TrashServiceTest {

	private val userId = UUID.randomUUID()
	private val trash = FakeTrashRepository()
	private val service = TrashService(trash, FakeObjectStorage(), DirectTransaction(), Clock.systemUTC())

	@Test
	fun `휴지통자료가있을때_되살리면_휴지통에서꺼낸뒤그번호의처리를다시거는지`() {
		// given
		trash.existing += listOf(3L, 5L)

		// when
		service.restore(userId, listOf(5, 3, 5))

		// then
		assertEquals(listOf("setTrashedAt [5, 3] null", "requeueUnprocessed [5, 3]"), trash.calls)
	}

	@Test
	fun `휴지통에없는번호가섞였을때_되살리면_처리를다시걸지않는지`() {
		// given
		trash.existing += 3L

		// when
		assertFailsWith<ApiProblem> { service.restore(userId, listOf(3, 9)) }

		// then
		assertTrue(trash.calls.isEmpty())
	}

	@Test
	fun `자료가있을때_버리면_처리를다시걸지않는지`() {
		// given
		trash.existing += 3L

		// when
		service.moveToTrash(userId, listOf(3))

		// then
		assertTrue(trash.calls.none { it.startsWith("requeueUnprocessed") })
	}

	private class DirectTransaction : TransactionTemplate() {
		override fun <T : Any?> execute(action: TransactionCallback<T>): T = action.doInTransaction(SimpleTransactionStatus())!!
	}

	private class FakeTrashRepository : TrashRepository {
		val existing = mutableSetOf<Long>()
		val calls = mutableListOf<String>()

		override fun findRefsForUpdate(userId: UUID, numbers: Collection<Long>, inTrash: Boolean, notBefore: Instant?): List<ItemRef> =
			numbers.filter { it in existing }.map { ItemRef(it, "자료 $it") }

		override fun setTrashedAt(userId: UUID, numbers: Collection<Long>, trashedAt: Instant?) {
			calls += "setTrashedAt $numbers $trashedAt"
		}

		override fun requeueUnprocessed(userId: UUID, numbers: Collection<Long>) {
			calls += "requeueUnprocessed $numbers"
		}

		override fun findTrashed(userId: UUID, after: TrashCursor?, limit: Int, notBefore: Instant): List<TrashedItem> = emptyList()
		override fun countTrashed(userId: UUID, notBefore: Instant): Long = 0
		override fun deleteTrashed(userId: UUID): List<String?> = emptyList()
		override fun deleteTrashedBefore(boundary: Instant): List<String?> = emptyList()
		override fun recordOrphans(objectPaths: Collection<String>) = Unit
		override fun findOrphans(limit: Int): List<String> = emptyList()
		override fun forgetOrphan(objectPath: String) = Unit
		override fun deleteStaleUploads(before: Instant): List<String> = emptyList()
	}
}
