package com.unwrap.grep.features.account.adapters.http

import com.unwrap.grep.features.account.api.ConnectionPrincipal
import com.unwrap.grep.features.account.domain.ConnectionEndReason
import com.unwrap.grep.features.account.domain.ConnectionNotice
import com.unwrap.grep.features.account.domain.ConnectionRepository
import com.unwrap.grep.features.account.domain.ConnectionService
import com.unwrap.grep.features.account.domain.ConnectionSummary
import com.unwrap.grep.features.account.domain.EndConnectionResult
import com.unwrap.grep.features.account.domain.RefreshTarget
import com.unwrap.grep.shared.kernel.ApiErrorHandler
import com.unwrap.grep.shared.kernel.CURRENT_USER_ID
import org.springframework.http.MediaType
import org.springframework.test.web.servlet.MockMvc
import org.springframework.test.web.servlet.ResultActionsDsl
import org.springframework.test.web.servlet.post
import org.springframework.test.web.servlet.setup.MockMvcBuilders
import java.time.Clock
import java.time.Instant
import java.util.UUID
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/** 알림 요청의 본문에 따라 어느 길로 가는지(openapi `takeConnectionNotices`, ADR-0030). DB 없이 본다. */
class ConnectionNoticesControllerTest {

	private val userId = UUID.randomUUID()
	private val sessionId = UUID.randomUUID()
	private val repository = RecordingConnectionRepository()
	private val mockMvc: MockMvc = MockMvcBuilders
		.standaloneSetup(ConnectionsController(ConnectionService(repository, Clock.systemUTC()), "http://grep.test"))
		.setControllerAdvice(ApiErrorHandler())
		.build()

	private fun postNotices(type: MediaType?, body: String?): ResultActionsDsl = mockMvc.post("/connections/notices") {
		requestAttr(CURRENT_USER_ID, userId)
		requestAttr(AccountSessionFilter.CURRENT_SESSION_ID, sessionId)
		type?.let { contentType = it }
		body?.let { content = it }
	}

	@Test
	fun `다른기기에서끊은알림이있을때_읽은번호를보내면_그번호만이세션이본것으로두고남은알림을번호와함께주는지`() {
		// given
		repository.pending = listOf(ConnectionNotice(5, "Cursor", ConnectionEndReason.USER))

		// when
		val response = postNotices(MediaType.APPLICATION_JSON, """{"seen":[2,3]}""")

		// then
		response.andExpect {
			status { isOk() }
			content { json("""{"ended":[{"number":5,"client":"Cursor","reason":"revoked"}]}""") }
		}
		assertEquals(listOf(Triple(userId, sessionId, listOf(2, 3))), repository.seen)
		assertTrue(repository.taken.isEmpty())
	}

	@Test
	fun `읽은번호가없거나잘못된본문이면_400이고아무것도본것으로두지않는지`() {
		// when / then
		listOf("{}", """{"seen":[0]}""", """{"seen":[null]}""", """{"seen":["a"]}""").forEach { body ->
			postNotices(MediaType.APPLICATION_JSON, body).andExpect { status { isBadRequest() } }
		}
		assertTrue(repository.seen.isEmpty())
	}

	@Test
	fun `본문없이부르는옛앱일때_폼형식헤더가있거나없어도_알림을주며본것으로두는지`() {
		// given: 안드로이드 HttpURLConnection은 본문 없는 POST에도 폼 형식 헤더를 붙일 수 있다
		repository.pending = listOf(ConnectionNotice(1, "Claude Code", ConnectionEndReason.EXPIRED))
		val types = listOf(null, MediaType.APPLICATION_FORM_URLENCODED)

		// when
		val responses = types.map { postNotices(it, body = null) }

		// then
		responses.forEach { response ->
			response.andExpect {
				status { isOk() }
				content { json("""{"ended":[{"number":1,"client":"Claude Code","reason":"expired"}]}""") }
			}
		}
		assertEquals(types.map { userId to sessionId }, repository.taken)
	}

	/** 알림 호출만 남기는 저장소. */
	private class RecordingConnectionRepository : ConnectionRepository {
		var pending = emptyList<ConnectionNotice>()
		val seen = mutableListOf<Triple<UUID, UUID, List<Int>>>()
		val taken = mutableListOf<Pair<UUID, UUID>>()

		override fun pendingNotices(userId: UUID, sessionId: UUID) = pending
		override fun markNoticesSeen(userId: UUID, sessionId: UUID, numbers: List<Int>, at: Instant) {
			seen += Triple(userId, sessionId, numbers)
		}

		override fun takeNotices(userId: UUID, sessionId: UUID, at: Instant): List<ConnectionNotice> {
			taken += userId to sessionId
			return pending
		}

		override fun expireStale(userId: UUID, idleBefore: Instant, createdBefore: Instant, at: Instant) = Unit
		override fun create(userId: UUID, clientId: String, accessHash: String, refreshHash: String, accessExpiresAt: Instant): Int = unused()
		override fun findActiveByAccess(accessHash: String, now: Instant): ConnectionPrincipal? = unused()
		override fun findByRefresh(refreshHash: String): RefreshTarget? = unused()
		override fun rotate(connectionId: UUID, oldRefreshHash: String, accessHash: String, refreshHash: String, accessExpiresAt: Instant): Boolean = unused()
		override fun markRead(connectionId: UUID, at: Instant) = unused()
		override fun listActive(userId: UUID): List<ConnectionSummary> = unused()
		override fun end(userId: UUID, sessionId: UUID, number: Int, reason: ConnectionEndReason, at: Instant): EndConnectionResult = unused()
		override fun endAll(userId: UUID, reason: ConnectionEndReason, at: Instant): Int = unused()

		private fun unused(): Nothing = error("알림 테스트에서 부르지 않는다")
	}
}
