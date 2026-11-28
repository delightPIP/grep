package com.unwrap.grep.app

import jakarta.servlet.FilterChain
import jakarta.servlet.http.HttpServletRequest
import jakarta.servlet.http.HttpServletResponse
import org.slf4j.LoggerFactory
import org.springframework.core.Ordered
import org.springframework.core.annotation.Order
import org.springframework.stereotype.Component
import org.springframework.web.filter.OncePerRequestFilter
import org.springframework.web.servlet.HandlerMapping

/**
 * 오래 걸린 요청만 처리 시간을 남긴다. 웹은 10초(COM-010)에서 기다리기를 멈추므로, 서버 쪽 시간이 있어야 원인을 가린다.
 * 실제 주소에는 묶음 이름·검색어 같은 사용자 정보가 들어갈 수 있어, 경로 패턴(`/bundles/{name}`)만 적고 쿼리는 적지 않는다.
 */
@Component
@Order(Ordered.HIGHEST_PRECEDENCE)
class SlowRequestLogFilter(private val nanoTime: () -> Long = System::nanoTime) : OncePerRequestFilter() {
	private val log = LoggerFactory.getLogger(javaClass)

	override fun doFilterInternal(request: HttpServletRequest, response: HttpServletResponse, chain: FilterChain) {
		val started = nanoTime()
		try {
			chain.doFilter(request, response)
		} finally {
			val millis = (nanoTime() - started) / 1_000_000
			if (millis >= SLOW_MILLIS) {
				val pattern = request.getAttribute(HandlerMapping.BEST_MATCHING_PATTERN_ATTRIBUTE) as? String ?: "-"
				log.warn("느린 요청 {} {} {} {}ms", request.method, pattern, response.status, millis)
			}
		}
	}

	private companion object {
		const val SLOW_MILLIS = 2000L
	}
}
