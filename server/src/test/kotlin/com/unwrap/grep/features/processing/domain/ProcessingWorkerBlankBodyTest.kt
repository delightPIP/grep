package com.unwrap.grep.features.processing.domain

import com.unwrap.grep.features.archive.api.ItemOriginals
import com.unwrap.grep.features.archive.api.LowPriorityGate
import com.unwrap.grep.features.archive.api.ProcessingJob
import com.unwrap.grep.features.archive.api.ProcessingOutcome
import com.unwrap.grep.features.archive.api.ProcessingQueue
import com.unwrap.grep.features.processing.testing.FakeLinkFetcher
import com.unwrap.grep.features.processing.testing.FakeSummarizer
import java.time.Clock
import java.time.Duration
import java.time.Instant
import java.util.UUID
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/** 본문이 완전히 빈 자료는 요약하지 않고 `글자 없음`으로 둔다(COM-004 사용자 문구, #333 U20-A-07). */
class ProcessingWorkerBlankBodyTest {

	private val fetcher = FakeLinkFetcher()
	private val summarizer = FakeSummarizer().apply {
		respond = { SummaryResult.Summary("제목으로 지은 요약", "제목으로 지은 넘길 요약", emptyList(), null) }
	}
	private val queue = SingleJobQueue()
	private var original = ByteArray(0)

	private val worker = ProcessingWorker(
		queue = queue,
		originals = object : ItemOriginals {
			override fun read(objectPath: String, maxBytes: Long): ByteArray = original
		},
		fetcher = fetcher,
		documents = object : DocumentText {
			override fun pdf(bytes: ByteArray): ExtractResult = ExtractResult.Unreadable
			override fun docx(bytes: ByteArray): ExtractResult = ExtractResult.Unreadable
		},
		summarizer = summarizer,
		clock = Clock.systemUTC(),
		limits = ProcessingLimits(dailyLimit = 0, directSaveReserve = 0),
	)

	@Test
	fun `본문이빈HTML링크일때_처리하면_요약을부르지않고가져온제목만남겨글자없음으로두는지`() {
		// given: 스크립트로 그리는 페이지. 제목만 있고 글자가 없다
		queue.job = job(kind = "link", url = "https://example.com/app")
		val html = "<title>결제 대시보드</title><body><div id=\"root\">&nbsp;</div><script>render()</script></body>"
		fetcher.respond = { FetchResult.Fetched(html.toByteArray(), "text/html", "utf-8", false) }

		// when
		worker.runOnce()

		// then
		assertEquals(
			ProcessingOutcome.Blocked(reason = "no_text", searchBody = null, fetchedTitle = "결제 대시보드"),
			queue.outcome,
		)
		assertTrue(summarizer.calls.isEmpty())
	}

	@Test
	fun `공백뿐인글파일일때_처리하면_요약을부르지않고글자없음으로두는지`() {
		// given
		queue.job = job(kind = "file", objectPath = "user-1/blank", fileFormat = "md")
		original = " \n\t\n".toByteArray()

		// when
		worker.runOnce()

		// then
		assertEquals(ProcessingOutcome.Blocked(reason = "no_text", searchBody = null), queue.outcome)
		assertTrue(summarizer.calls.isEmpty())
	}

	private fun job(kind: String, url: String? = null, objectPath: String? = null, fileFormat: String? = null) = ProcessingJob(
		jobId = 1,
		userId = UUID.randomUUID(),
		attempts = 1,
		inTrash = false,
		kind = kind,
		title = url ?: "blank.md",
		source = null,
		url = url,
		textBody = null,
		objectPath = objectPath,
		fileFormat = fileFormat,
	)

	/** 작업 하나를 주고 마지막 결과를 남기는 큐. */
	private class SingleJobQueue : ProcessingQueue {
		var job: ProcessingJob? = null
		var outcome: ProcessingOutcome? = null

		override fun claimNext(lease: Duration, lowPriorityGate: LowPriorityGate?): ProcessingJob? = job
		override fun countClaimedSince(userId: UUID, since: Instant): Int = 1
		override fun finish(job: ProcessingJob, outcome: ProcessingOutcome): Boolean {
			this.outcome = outcome
			return true
		}

		override fun discard(job: ProcessingJob) = Unit
		override fun retryLater(job: ProcessingJob, delay: Duration, error: String) = Unit
	}
}
