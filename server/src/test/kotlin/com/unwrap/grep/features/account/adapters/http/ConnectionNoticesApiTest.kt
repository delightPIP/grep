package com.unwrap.grep.features.account.adapters.http

import com.unwrap.grep.features.account.testing.ConnectionApiTestSupport
import com.unwrap.grep.support.FakeSupabaseAuth
import org.hamcrest.Matchers.contains
import org.springframework.test.web.servlet.ResultActionsDsl
import java.util.UUID
import kotlin.test.Test

/** 연결 끊김 알림을 누구에게 언제까지 주는지. 근거: ACC-002 규칙 9·11, ADR-0030, openapi `takeConnectionNotices`. */
class ConnectionNoticesApiTest : ConnectionApiTestSupport() {

	private fun ResultActionsDsl.andExpectNoNotices() = andExpect {
		status { isOk() }
		jsonPath("$.ended.length()") { value(0) }
	}

	/** 만료로 끝난 연결 [clients]. 번호는 1부터다. */
	private fun expiredConnections(vararg clients: String): String {
		val token = newUser()
		clients.forEach { connect(token, it) }
		jdbc.sql("UPDATE connections SET access_expires_at = now() - interval '31 days' WHERE user_id = :userId")
			.param("userId", userIdOf(token)).update()
		return token
	}

	@Test
	fun `두기기에서로그인했을때_한기기에서연결을끊으면_다른기기에만한번알리는지`() {
		// given
		val (phone, laptop) = twoDevices()
		connect(phone, "Claude Code")

		// when
		endConnection(phone, 1).andExpect { jsonPath("$.result") { value("ended") } }
		val onPhone = takeNotices(phone)
		val onLaptop = takeNotices(laptop)
		val again = takeNotices(laptop)

		// then
		onPhone.andExpectNoNotices()
		onLaptop.andExpect {
			jsonPath("$.ended[*].client") { value(contains("Claude Code")) }
			jsonPath("$.ended[*].reason") { value(contains("revoked")) }
		}
		again.andExpectNoNotices()
	}

	@Test
	fun `연결을끊은뒤일때_새로로그인한기기가열면_알리지않는지`() {
		// given
		val subject = UUID.randomUUID().toString()
		val phone = FakeSupabaseAuth.token(sub = subject)
		connect(phone)
		endConnection(phone, 1)

		// when
		val onNewDevice = takeNotices(FakeSupabaseAuth.token(sub = subject))

		// then
		onNewDevice.andExpectNoNotices()
	}

	@Test
	fun `한기기에서끊은연결일때_그기기가또끊어도_다른기기에알림이남는지`() {
		// given: 첫 응답을 받지 못해 같은 기기가 다시 보냈다
		val (phone, laptop) = twoDevices()
		connect(phone, "Claude Code")
		endConnection(phone, 1)

		// when
		val retried = endConnection(phone, 1)

		// then
		retried.andExpect { jsonPath("$.result") { value("alreadyEnded") } }
		takeNotices(laptop).andExpect { jsonPath("$.ended[*].client") { value(contains("Claude Code")) } }
	}

	@Test
	fun `다른기기에서끊은연결일때_이기기에서도끊으면_이미끊김으로알렸으니알림을주지않는지`() {
		// given
		val (phone, laptop) = twoDevices()
		connect(phone, "Claude Code")
		endConnection(phone, 1)

		// when
		val ended = endConnection(laptop, 1)

		// then
		ended.andExpect { jsonPath("$.result") { value("alreadyEnded") } }
		takeNotices(laptop).andExpectNoNotices()
	}

	@Test
	fun `알림응답을읽지못했을때_확인없이다시열면_같은알림을번호와함께다시주는지`() {
		// given
		val token = expiredConnections("Claude Code")
		readNotices(token)

		// when
		val again = readNotices(token)

		// then
		again.andExpect {
			jsonPath("$.ended[*].number") { value(contains(1)) }
			jsonPath("$.ended[*].client") { value(contains("Claude Code")) }
			jsonPath("$.ended[*].reason") { value(contains("expired")) }
		}
	}

	@Test
	fun `알림이둘일때_하나를읽었다고알리면_그것만빼고주는지`() {
		// given
		val token = expiredConnections("Claude Code", "ChatGPT")
		readNotices(token)

		// when
		val rest = readNotices(token, 1)

		// then
		rest.andExpect { jsonPath("$.ended[*].number") { value(contains(2)) } }
		readNotices(token).andExpect { jsonPath("$.ended[*].number") { value(contains(2)) } }
	}

	@Test
	fun `한기기에서끊은연결일때_그기기가읽었다고보내도_다른기기에알림이남는지`() {
		// given
		val (phone, laptop) = twoDevices()
		connect(phone, "Claude Code")
		endConnection(phone, 1)

		// when
		readNotices(phone, 1).andExpectNoNotices()

		// then
		readNotices(laptop).andExpect { jsonPath("$.ended[*].number") { value(contains(1)) } }
	}
}
