package com.unwrap.grep.app

import org.assertj.core.api.Assertions.assertThat
import org.junit.jupiter.api.Test

class HealthControllerTest {

	private class CountingPing(private val fails: Boolean = false) : DatabasePing {
		var calls = 0

		override fun ping() {
			calls++
			if (fails) error("DB에 닿지 못함")
		}
	}

	@Test
	fun `health를부르면_DB를한번건드리고_ok를주는지`() {
		// given: Supabase 무료 프로젝트가 쉬지 않게 /health가 DB를 건드린다(ADR-0011 결정 6)
		val ping = CountingPing()

		// when
		val response = HealthController(ping).health()

		// then
		assertThat(ping.calls).isEqualTo(1)
		assertThat(response.status).isEqualTo("ok")
	}

	@Test
	fun `DB에닿지못할때_health를부르면_그래도ok를주는지`() {
		// given: DB가 잠깐 안 될 때 Render 상태 확인이 서버를 다시 띄우지 않게 한다
		val ping = CountingPing(fails = true)

		// when
		val response = HealthController(ping).health()

		// then
		assertThat(response.status).isEqualTo("ok")
	}
}
