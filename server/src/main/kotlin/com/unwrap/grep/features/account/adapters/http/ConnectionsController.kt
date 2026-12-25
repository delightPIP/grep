package com.unwrap.grep.features.account.adapters.http

import com.unwrap.grep.features.account.adapters.http.AccountSessionFilter.Companion.CURRENT_SESSION_ID
import com.unwrap.grep.features.account.domain.ConnectionEndReason
import com.unwrap.grep.features.account.domain.ConnectionNotice
import com.unwrap.grep.features.account.domain.ConnectionService
import com.unwrap.grep.features.account.domain.EndConnectionResult
import com.unwrap.grep.shared.kernel.ApiErrorCode
import com.unwrap.grep.shared.kernel.ApiProblem
import com.unwrap.grep.shared.kernel.CURRENT_USER_ID
import com.unwrap.grep.shared.kernel.CountResponse
import org.springframework.beans.factory.annotation.Value
import org.springframework.http.MediaType
import org.springframework.web.bind.annotation.DeleteMapping
import org.springframework.web.bind.annotation.GetMapping
import org.springframework.web.bind.annotation.PathVariable
import org.springframework.web.bind.annotation.PostMapping
import org.springframework.web.bind.annotation.RequestAttribute
import org.springframework.web.bind.annotation.RequestBody
import org.springframework.web.bind.annotation.RestController
import java.time.Instant
import java.util.UUID

/** openapi `Connection`. */
data class ConnectionResponse(val number: Int, val client: String, val connectedAt: Instant, val lastReadAt: Instant?)

/** openapi `ConnectionList`. */
data class ConnectionListResponse(val mcpUrl: String, val connections: List<ConnectionResponse>)

/** openapi `EndConnectionResult`. */
data class EndConnectionResponse(val result: String, val client: String)

/** openapi `ConnectionNoticesRequest`. */
data class ConnectionNoticesRequest(val seen: List<Int?>?)

/** openapi `ConnectionNotices`. */
data class ConnectionNoticesResponse(val ended: List<EndedConnection>) {
	data class EndedConnection(val number: Int, val client: String, val reason: String)

	companion object {
		fun of(notices: List<ConnectionNotice>) = ConnectionNoticesResponse(
			notices.map { EndedConnection(it.number, it.client, if (it.reason == ConnectionEndReason.EXPIRED) "expired" else "revoked") },
		)
	}
}

/** AI 도구 연결 목록과 끊기(ACC-002 규칙 4·6~11). 그렙 앱이 Supabase 토큰으로 부른다. */
@RestController
class ConnectionsController(
	private val connections: ConnectionService,
	@Value("\${grep.public-url}") publicUrl: String,
) {
	private val mcpUrl = "${publicUrl.trimEnd('/')}/mcp"

	@GetMapping("/connections")
	fun list(@RequestAttribute(CURRENT_USER_ID) userId: UUID) = ConnectionListResponse(
		mcpUrl = mcpUrl,
		connections = connections.list(userId).map { ConnectionResponse(it.number, it.client, it.connectedAt, it.lastReadAt) },
	)

	@DeleteMapping("/connections/{number}")
	fun end(
		@RequestAttribute(CURRENT_USER_ID) userId: UUID,
		@RequestAttribute(CURRENT_SESSION_ID) sessionId: UUID,
		@PathVariable number: String,
	): EndConnectionResponse {
		val parsed = number.toIntOrNull()?.takeIf { it >= 1 } ?: throw ApiProblem.invalidRequest("number must be a positive integer")
		return when (val result = connections.end(userId, sessionId, parsed)) {
			is EndConnectionResult.Ended -> EndConnectionResponse("ended", result.client)
			is EndConnectionResult.AlreadyEnded -> EndConnectionResponse("alreadyEnded", result.client)
			EndConnectionResult.NotFound -> throw ApiProblem(ApiErrorCode.NOT_FOUND)
		}
	}

	@PostMapping("/connections/revoke-all")
	fun endAll(@RequestAttribute(CURRENT_USER_ID) userId: UUID) = CountResponse(connections.endAll(userId))

	@PostMapping("/connections/notices", consumes = [MediaType.APPLICATION_JSON_VALUE])
	fun readNotices(
		@RequestAttribute(CURRENT_USER_ID) userId: UUID,
		@RequestAttribute(CURRENT_SESSION_ID) sessionId: UUID,
		@RequestBody request: ConnectionNoticesRequest,
	): ConnectionNoticesResponse {
		val seen = request.seen ?: throw ApiProblem.invalidRequest("seen is required")
		if (seen.any { it == null || it < 1 }) throw ApiProblem.invalidRequest("seen must be positive integers")
		return ConnectionNoticesResponse.of(connections.readNotices(userId, sessionId, seen.filterNotNull()))
	}

	/** 본문 없이 부르는 옛 앱. 읽었다고 알리지 못하므로 주는 순간 본 것으로 둔다(ADR-0030). */
	@PostMapping("/connections/notices")
	fun takeNotices(@RequestAttribute(CURRENT_USER_ID) userId: UUID, @RequestAttribute(CURRENT_SESSION_ID) sessionId: UUID) =
		ConnectionNoticesResponse.of(connections.takeNotices(userId, sessionId))
}
