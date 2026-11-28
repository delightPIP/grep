package com.unwrap.grep.app

import org.assertj.core.api.Assertions.assertThat
import org.junit.jupiter.api.Test
import org.junit.jupiter.api.extension.ExtendWith
import org.springframework.boot.test.system.CapturedOutput
import org.springframework.boot.test.system.OutputCaptureExtension
import org.springframework.mock.web.MockFilterChain
import org.springframework.mock.web.MockHttpServletRequest
import org.springframework.mock.web.MockHttpServletResponse
import org.springframework.web.servlet.HandlerMapping

@ExtendWith(OutputCaptureExtension::class)
class SlowRequestLogFilterTest {

	private fun filterTaking(millis: Long): SlowRequestLogFilter {
		val ticks = ArrayDeque(listOf(0L, millis * 1_000_000))
		return SlowRequestLogFilter(nanoTime = { ticks.removeFirst() })
	}

	private fun request(): MockHttpServletRequest =
		MockHttpServletRequest("POST", "/bundles/비밀묶음/items").apply {
			setAttribute(HandlerMapping.BEST_MATCHING_PATTERN_ATTRIBUTE, "/bundles/{name}/items")
		}

	@Test
	fun `요청이2초를넘을때_처리하면_경로패턴과상태와시간을경고로남기는지`(output: CapturedOutput) {
		// given: 첫 파일 저장이 10초를 넘긴 원인을 확정하려면 느린 요청 시간이 필요하다
		val filter = filterTaking(2500)
		val response = MockHttpServletResponse().apply { status = 201 }

		// when
		filter.doFilter(request(), response, MockFilterChain())

		// then: 실제 주소의 묶음 이름(사용자 정보)은 남기지 않는다
		assertThat(output.out).contains("느린 요청 POST /bundles/{name}/items 201 2500ms")
		assertThat(output.out).doesNotContain("비밀묶음")
	}

	@Test
	fun `요청이빠를때_처리하면_남기지않는지`(output: CapturedOutput) {
		// given
		val filter = filterTaking(1999)

		// when
		filter.doFilter(request(), MockHttpServletResponse(), MockFilterChain())

		// then
		assertThat(output.out).doesNotContain("느린 요청")
	}
}
