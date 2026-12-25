package com.unwrap.grep.features.account.domain

import com.unwrap.grep.features.account.api.ConnectionPrincipal
import java.time.Clock
import java.time.Instant
import java.time.ZoneId
import java.time.ZoneOffset
import java.util.UUID
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotNull
import kotlin.test.assertNull

class ConnectionServiceGraceTest {

	private class MutableClock(var current: Instant) : Clock() {
		override fun getZone(): ZoneId = ZoneOffset.UTC
		override fun withZone(zone: ZoneId): Clock = this
		override fun instant(): Instant = current
	}

	private class FakeConnectionRepository(private val createdAt: Instant) : ConnectionRepository {
		val connectionId: UUID = UUID.randomUUID()
		val userId: UUID = UUID.randomUUID()
		val clientId: String = "client-1"
		var accessHash: String = ""
		var refreshHash: String = ""
		var lastIssuedAt: Instant = createdAt
		var ended: Boolean = false

		override fun create(userId: UUID, clientId: String, accessHash: String, refreshHash: String, accessExpiresAt: Instant): Int {
			this.accessHash = accessHash
			this.refreshHash = refreshHash
			return 1
		}

		override fun findActiveByAccess(accessHash: String, now: Instant): ConnectionPrincipal? = null

		override fun findByRefresh(refreshHash: String): RefreshTarget? =
			if (refreshHash == this.refreshHash) {
				RefreshTarget(connectionId, userId, clientId, createdAt, lastIssuedAt, ended)
			} else {
				null
			}

		override fun rotate(
			connectionId: UUID,
			oldRefreshHash: String,
			accessHash: String,
			refreshHash: String,
			accessExpiresAt: Instant,
		): Boolean {
			if (oldRefreshHash != this.refreshHash || ended) return false
			this.accessHash = accessHash
			this.refreshHash = refreshHash
			this.lastIssuedAt = accessExpiresAt.minus(ConnectionTokens.ACCESS_TTL)
			return true
		}

		override fun markRead(connectionId: UUID, at: Instant) {}
		override fun expireStale(userId: UUID, idleBefore: Instant, createdBefore: Instant, at: Instant) {}
		override fun listActive(userId: UUID): List<ConnectionSummary> = emptyList()
		override fun end(userId: UUID, sessionId: UUID, number: Int, reason: ConnectionEndReason, at: Instant): EndConnectionResult {
			ended = true
			return EndConnectionResult.Ended("AI")
		}

		override fun endAll(userId: UUID, reason: ConnectionEndReason, at: Instant): Int {
			ended = true
			return 1
		}

		override fun pendingNotices(userId: UUID, sessionId: UUID): List<ConnectionNotice> = emptyList()
		override fun markNoticesSeen(userId: UUID, sessionId: UUID, numbers: List<Int>, at: Instant) {}
		override fun takeNotices(userId: UUID, sessionId: UUID, at: Instant): List<ConnectionNotice> = emptyList()
	}

	@Test
	fun `갱신토큰을바꾼뒤1분안일때_직전토큰으로다시요청하면_같은새토큰을돌려주는지`() {
		// given
		val start = Instant.parse("2026-12-20T00:00:00Z")
		val clock = MutableClock(start)
		val repo = FakeConnectionRepository(start)
		val service = ConnectionService(repo, clock)
		val initial = service.open(repo.userId, repo.clientId)

		// when
		val first = service.refresh(initial.refreshToken, repo.clientId)
		clock.current = start.plusSeconds(30)
		val retry = service.refresh(initial.refreshToken, repo.clientId)
		clock.current = start.plusSeconds(61)
		val expired = service.refresh(initial.refreshToken, repo.clientId)

		// then
		assertNotNull(first)
		assertEquals(first, retry)
		assertNull(expired)
	}
}
