package com.unwrap.grep.features.account.domain

import java.time.Clock
import java.time.Instant
import java.time.ZoneId
import java.time.ZoneOffset
import kotlin.test.Test
import kotlin.test.assertNotNull
import kotlin.test.assertNull

class PendingAuthorizationsTest {
	private val clock = TickingClock(Instant.parse("2026-12-18T12:00:00Z"))
	private val pending = PendingAuthorizations(clock)
	private val client = OAuthClient("client-1", "Claude Code", listOf("http://localhost/cb"))

	@Test
	fun `대기요청이가득찼을때_새요청을시작하면_막지않고받는지`() {
		// given: 상한 1000개
		repeat(1000) { start() }

		// when
		val started = start()

		// then
		assertNotNull(pending.find(started.id))
	}

	@Test
	fun `대기요청이가득찼을때_새요청을시작하면_가장오래된요청만내보내는지`() {
		// given
		val oldest = start()
		val second = start()
		repeat(998) { start() }

		// when
		start()

		// then
		assertNull(pending.find(oldest.id))
		assertNotNull(pending.find(second.id))
	}

	@Test
	fun `10분이지난요청이있을때_찾으면_없다고답하는지`() {
		// given
		val started = start()

		// when
		clock.advanceSeconds(10 * 60 + 1)

		// then
		assertNull(pending.find(started.id))
	}

	private fun start(): PendingAuthorization {
		clock.advanceSeconds(0.001)
		return pending.start(AuthorizationRequest(client, "http://localhost/cb", "challenge", "st-1"))
	}

	private class TickingClock(private var now: Instant) : Clock() {
		fun advanceSeconds(seconds: Number) {
			now = now.plusNanos((seconds.toDouble() * 1_000_000_000).toLong())
		}

		override fun instant(): Instant = now
		override fun getZone(): ZoneId = ZoneOffset.UTC
		override fun withZone(zone: ZoneId): Clock = this
	}
}
