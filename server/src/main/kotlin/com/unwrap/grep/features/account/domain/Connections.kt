package com.unwrap.grep.features.account.domain

import com.unwrap.grep.features.account.api.ConnectionAccess
import com.unwrap.grep.features.account.api.ConnectionPrincipal
import java.time.Clock
import java.time.Instant
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap

/** `연결` 목록의 한 줄(ACC-002 규칙 7). [client]는 OAuth 클라이언트 등록 이름이다. */
data class ConnectionSummary(val number: Int, val client: String, val connectedAt: Instant, val lastReadAt: Instant?)

/** 끊긴 까닭(V4 `end_reason`). */
enum class ConnectionEndReason(val value: String) {
	/** `연결 끊기`(ACC-002 규칙 8). 끊은 기기는 이미 알므로 다른 기기에만 `다른 기기에서 끊음`으로 알린다(ADR-0030). */
	USER("user"),

	/** `로그아웃 모든기기`(ACC-002 규칙 4). 알림 이유 `다른 기기에서 끊음`. */
	REVOKED("revoked"),

	/** 갱신 토큰 미사용·최대 기간 초과(ACC-002 규칙 11). 알림 이유 `로그인 만료`. */
	EXPIRED("expired");

	companion object {
		fun of(value: String): ConnectionEndReason = entries.first { it.value == value }
	}
}

sealed interface EndConnectionResult {
	data class Ended(val client: String) : EndConnectionResult
	data class AlreadyEnded(val client: String) : EndConnectionResult
	data object NotFound : EndConnectionResult
}

/** 사용자가 모르는 사이 끊긴 연결(ACC-002 규칙 11). [number]는 읽었다고 알릴 때 쓰는 연결 번호다. */
data class ConnectionNotice(val number: Int, val client: String, val reason: ConnectionEndReason)

/** 갱신 요청이 가리키는 연결. [lastIssuedAt]은 마지막으로 토큰을 준 시각이다. */
data class RefreshTarget(
	val connectionId: UUID,
	val userId: UUID,
	val clientId: String,
	val createdAt: Instant,
	val lastIssuedAt: Instant,
	val ended: Boolean,
)

/** 발급한 토큰 한 쌍. 원문은 응답에만 쓴다. */
data class IssuedTokens(val accessToken: String, val refreshToken: String, val expiresInSeconds: Long)

interface ConnectionRepository {
	/** 사용자별 연결 번호를 하나 올려 붙이고 연결을 만든다. 같은 트랜잭션 안에서 부른다. */
	fun create(userId: UUID, clientId: String, accessHash: String, refreshHash: String, accessExpiresAt: Instant): Int

	fun findActiveByAccess(accessHash: String, now: Instant): ConnectionPrincipal?

	fun findByRefresh(refreshHash: String): RefreshTarget?

	/** 갱신 토큰이 [oldRefreshHash] 그대로이고 끊기지 않았을 때만 바꾼다. 동시에 두 번 갱신하면 하나만 이긴다. */
	fun rotate(connectionId: UUID, oldRefreshHash: String, accessHash: String, refreshHash: String, accessExpiresAt: Instant): Boolean

	fun markRead(connectionId: UUID, at: Instant)

	/** 미사용·최대 기간을 넘긴 내 연결을 `expired`로 끝낸다. */
	fun expireStale(userId: UUID, idleBefore: Instant, createdBefore: Instant, at: Instant)

	fun listActive(userId: UUID): List<ConnectionSummary>

	/** [sessionId]는 끊는 기기의 세션이다. 이 세션에는 끊김을 알리지 않는다. */
	fun end(userId: UUID, sessionId: UUID, number: Int, reason: ConnectionEndReason, at: Instant): EndConnectionResult

	fun endAll(userId: UUID, reason: ConnectionEndReason, at: Instant): Int

	/** 이 세션에 아직 알리지 않은 끊김. 표시는 바꾸지 않는다. */
	fun pendingNotices(userId: UUID, sessionId: UUID): List<ConnectionNotice>

	/** 이 세션에 알릴 끊김 가운데 [numbers]를 알린 것으로 표시한다. 다른 번호는 건너뛴다. */
	fun markNoticesSeen(userId: UUID, sessionId: UUID, numbers: List<Int>, at: Instant)

	/** 이 세션에 아직 알리지 않은 끊김을 돌려주고 알린 것으로 표시한다. */
	fun takeNotices(userId: UUID, sessionId: UUID, at: Instant): List<ConnectionNotice>
}

/**
 * AI 도구 연결의 토큰과 목록(ADR-BCK-015 결정 3, ACC-002). 토큰은 해시로만 다룬다.
 * 만료는 따로 도는 작업 없이 목록·알림·갱신 때 판정한다.
 */
open class ConnectionService(
	private val connections: ConnectionRepository,
	private val clock: Clock,
) : ConnectionAccess {

	/** 인가 코드를 바꿀 때(OAuth 토큰 엔드포인트) 연결을 새로 만든다. */
	open fun open(userId: UUID, clientId: String): IssuedTokens {
		val tokens = newTokens()
		connections.create(userId, clientId, ConnectionTokens.hash(tokens.accessToken), ConnectionTokens.hash(tokens.refreshToken), accessExpiresAt())
		return tokens
	}

	private data class GraceEntry(
		val connectionId: UUID,
		val userId: UUID,
		val clientId: String,
		val newRefreshHash: String,
		val tokens: IssuedTokens,
		val expiresAt: Instant,
	)

	private val refreshGrace = ConcurrentHashMap<String, GraceEntry>()

	/** 갱신 토큰 회전. 끊겼거나 기간을 넘겼거나 다른 클라이언트의 토큰이면 null(`invalid_grant`). 바꾼 뒤 1분간은 직전 토큰도 같은 새 토큰을 돌려준다. */
	open fun refresh(refreshToken: String, clientId: String?): IssuedTokens? {
		val oldHash = ConnectionTokens.hash(refreshToken)
		val now = clock.instant()
		evictExpiredGrace(now)
		refreshGrace[oldHash]?.let { entry ->
			if (now < entry.expiresAt && (clientId == null || clientId == entry.clientId)) {
				val current = connections.findByRefresh(entry.newRefreshHash)
				if (current != null && !current.ended && !isStale(current.createdAt, current.lastIssuedAt, now)) {
					return entry.tokens
				}
			}
			refreshGrace.remove(oldHash)
		}
		val target = connections.findByRefresh(oldHash) ?: return null
		if (target.ended || (clientId != null && clientId != target.clientId)) return null
		if (isStale(target.createdAt, target.lastIssuedAt, now)) {
			expireStale(target.userId, now)
			return null
		}
		val tokens = newTokens()
		val newRefreshHash = ConnectionTokens.hash(tokens.refreshToken)
		val rotated = connections.rotate(
			target.connectionId, oldHash,
			ConnectionTokens.hash(tokens.accessToken), newRefreshHash, accessExpiresAt(),
		)
		if (!rotated) return null
		refreshGrace[oldHash] = GraceEntry(
			connectionId = target.connectionId,
			userId = target.userId,
			clientId = target.clientId,
			newRefreshHash = newRefreshHash,
			tokens = tokens,
			expiresAt = now.plus(ConnectionTokens.REFRESH_GRACE),
		)
		return tokens
	}

	private fun evictExpiredGrace(now: Instant) {
		refreshGrace.entries.removeIf { !now.isBefore(it.value.expiresAt) }
	}

	override fun authenticate(accessToken: String): ConnectionPrincipal? =
		connections.findActiveByAccess(ConnectionTokens.hash(accessToken), clock.instant())

	override fun markRead(connectionId: UUID) = connections.markRead(connectionId, clock.instant())

	open fun list(userId: UUID): List<ConnectionSummary> {
		expireStale(userId, clock.instant())
		return connections.listActive(userId)
	}

	/** 같은 연결을 두 기기에서 동시에 끊어도 오류가 아니다(ACC-002 규칙 9). */
	open fun end(userId: UUID, sessionId: UUID, number: Int): EndConnectionResult {
		refreshGrace.entries.removeIf { it.value.userId == userId }
		return connections.end(userId, sessionId, number, ConnectionEndReason.USER, clock.instant())
	}

	open fun endAll(userId: UUID): Int {
		refreshGrace.entries.removeIf { it.value.userId == userId }
		return connections.endAll(userId, ConnectionEndReason.REVOKED, clock.instant())
	}

	/** 앱이 읽었다고 알린 [seen]만 본 것으로 두고 남은 알림을 준다. 응답을 잃어도 다음에 다시 준다(ADR-0030). */
	open fun readNotices(userId: UUID, sessionId: UUID, seen: List<Int>): List<ConnectionNotice> {
		val now = clock.instant()
		expireStale(userId, now)
		if (seen.isNotEmpty()) connections.markNoticesSeen(userId, sessionId, seen, now)
		return connections.pendingNotices(userId, sessionId)
	}

	/** 읽었다고 알리지 못하는 옛 앱용. 주는 순간 본 것으로 둔다. */
	open fun takeNotices(userId: UUID, sessionId: UUID): List<ConnectionNotice> {
		val now = clock.instant()
		expireStale(userId, now)
		return connections.takeNotices(userId, sessionId, now)
	}

	private fun expireStale(userId: UUID, now: Instant) =
		connections.expireStale(userId, now.minus(ConnectionTokens.IDLE_LIMIT), now.minus(ConnectionTokens.MAX_AGE), now)

	private fun isStale(createdAt: Instant, lastIssuedAt: Instant, now: Instant) =
		lastIssuedAt < now.minus(ConnectionTokens.IDLE_LIMIT) || createdAt < now.minus(ConnectionTokens.MAX_AGE)

	private fun newTokens() = IssuedTokens(
		accessToken = ConnectionTokens.newSecret(ACCESS_PREFIX),
		refreshToken = ConnectionTokens.newSecret(REFRESH_PREFIX),
		expiresInSeconds = ConnectionTokens.ACCESS_TTL.seconds,
	)

	private fun accessExpiresAt(): Instant = clock.instant().plus(ConnectionTokens.ACCESS_TTL)

	private companion object {
		const val ACCESS_PREFIX = "gca_"
		const val REFRESH_PREFIX = "gcr_"
	}
}
