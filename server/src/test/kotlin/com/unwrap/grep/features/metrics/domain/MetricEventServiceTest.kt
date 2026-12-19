package com.unwrap.grep.features.metrics.domain

import com.unwrap.grep.features.archive.api.ItemSavedTimes
import java.time.Clock
import java.time.Instant
import java.time.ZoneOffset
import java.util.UUID
import kotlin.test.Test
import kotlin.test.assertEquals

class MetricEventServiceTest {

	@Test
	fun `유효한자료가0건일때_넘기기복사를기록하면_행을남기지않는지`() {
		// given
		val recorded = mutableListOf<MetricEvent>()
		val service = MetricEventService(
			events = { recorded += it },
			savedTimes = object : ItemSavedTimes {
				override fun savedTimes(userId: UUID, numbers: Collection<Long>): List<Instant> = emptyList()
			},
			clock = Clock.fixed(Instant.parse("2026-12-20T00:00:00Z"), ZoneOffset.UTC),
		)

		// when
		service.handoffCopied(UUID.randomUUID(), listOf(999L), "bundle")

		// then
		assertEquals(0, recorded.size)
	}

	@Test
	fun `분당호출한도를넘었을때_넘기기복사를기록하면_60건까지만남기는지`() {
		// given
		val recorded = mutableListOf<MetricEvent>()
		val now = Instant.parse("2026-12-20T00:00:00Z")
		val userId = UUID.randomUUID()
		val service = MetricEventService(
			events = { recorded += it },
			savedTimes = object : ItemSavedTimes {
				override fun savedTimes(userId: UUID, numbers: Collection<Long>): List<Instant> = listOf(now)
			},
			clock = Clock.fixed(now, ZoneOffset.UTC),
		)

		// when
		repeat(MetricEventService.MAX_EVENTS_PER_MINUTE + 5) {
			service.handoffCopied(userId, listOf(1L), "bundle")
		}

		// then
		assertEquals(MetricEventService.MAX_EVENTS_PER_MINUTE, recorded.size)
		assertEquals("bundle", recorded.first().method)
	}
}
