package com.unwrap.grep.features.processing.domain

import com.unwrap.grep.features.archive.api.ProcessingOutcome
import com.unwrap.grep.features.archive.api.ProcessingQueue
import com.unwrap.grep.features.archive.testing.ArchiveApiTestSupport
import com.unwrap.grep.features.processing.testing.FakeLinkFetcher
import com.unwrap.grep.features.processing.testing.FakeProcessingConfiguration
import com.unwrap.grep.features.processing.testing.FakeSummarizer
import org.springframework.beans.factory.annotation.Autowired
import org.springframework.context.annotation.Import
import org.springframework.http.MediaType
import org.springframework.test.web.servlet.patch
import org.springframework.test.web.servlet.post
import java.util.concurrent.CompletableFuture
import java.util.concurrent.TimeUnit
import javax.sql.DataSource
import kotlin.test.BeforeTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

/**
 * 처리 워커 한 바퀴. 가짜 가져오기·요약과 실제 DB로 본다.
 * 근거: ARC-005 규칙 4·5·7·11, ARC-006, ARC-002, ARC-004 규칙 8, COM-004 규칙 6, COM-005 규칙 3·4, H-06.
 */
@Import(FakeProcessingConfiguration::class)
class ProcessingWorkerTest : ArchiveApiTestSupport() {

	@Autowired
	lateinit var worker: ProcessingWorker

	@Autowired
	lateinit var queue: ProcessingQueue

	@Autowired
	lateinit var dataSource: DataSource

	@Autowired
	lateinit var fetcher: FakeLinkFetcher

	@Autowired
	lateinit var summarizer: FakeSummarizer

	private val summary = SummaryResult.Summary("한 줄 요약", "넘길 요약입니다.", listOf("#결제", "위젯"), null)

	/** 다른 테스트가 남긴 작업을 집지 않게 기다리는 작업을 모두 끝낸다. */
	@BeforeTest
	fun clearQueue() {
		jdbc.sql("UPDATE item_jobs SET status = 'done' WHERE status IN ('queued', 'running')").update()
		summarizer.calls.clear()
		summarizer.respond = { summary }
		fetcher.respond = { FetchResult.Fetched("<title>결제 위젯 비교</title><p>토스와 포트원 본문</p>".toByteArray(), "text/html", "utf-8", false) }
	}

	private fun row(token: String, number: Long = 1): Map<String, Any?> =
		jdbc.sql(
			"""
			SELECT i.status, i.blocked_reason, i.title, i.list_summary, i.handoff_summary, i.partial_note,
			       array_to_string(i.tags, ',') AS tags, i.summary_model, i.summary_prompt_version, i.search_text,
			       i.body_text, i.body_length, i.body_from_image,
			       j.status AS job_status, j.attempts, j.run_at > now() AS deferred
			FROM items i JOIN item_jobs j ON j.item_id = i.id
			WHERE i.user_id = :userId AND i.number = :number
			""".trimIndent(),
		).param("userId", userIdOf(token)).param("number", number).query().singleRow()

	@Test
	fun `링크를저장했을때_처리하면_가져온제목과요약태그모델을쓰고찾기본문을채우는지`() {
		// given
		val token = newUser()
		saveLink(token, "https://example.com/pay").andExpect { status { isCreated() } }

		// when
		val worked = worker.runOnce()

		// then
		val item = row(token)
		assertTrue(worked)
		assertEquals("ready", item["status"])
		assertEquals("결제 위젯 비교", item["title"])
		assertEquals("한 줄 요약", item["list_summary"])
		assertEquals("넘길 요약입니다.", item["handoff_summary"])
		assertEquals("결제,위젯", item["tags"])
		assertEquals("fake-model", item["summary_model"])
		assertEquals("test", item["summary_prompt_version"])
		assertTrue((item["search_text"] as String).contains("포트원 본문"))
		assertEquals("done", item["job_status"])
		assertFalse(worker.runOnce())
	}

	@Test
	fun `가져온글에NUL이섞여있을때_처리하면_NUL을빼고ready로끝나는지`() {
		// given: PostgreSQL text는 NUL을 받지 않는다
		val token = newUser()
		saveLink(token, "https://example.com/notes.txt").andExpect { status { isCreated() } }
		fetcher.respond = { FetchResult.Fetched("앞\u0000뒤 본문".toByteArray(), "text/plain", "utf-8", false) }

		// when
		worker.runOnce()

		// then
		val item = row(token)
		assertEquals("ready", item["status"])
		assertTrue((item["search_text"] as String).contains("앞뒤 본문"))
		assertEquals("done", item["job_status"])
	}

	@Test
	fun `가져오다IOException이날때_처리하면_밖으로던지지않고미뤄다시넣는지`() {
		// given
		val token = newUser()
		saveLink(token, "https://example.com/reset").andExpect { status { isCreated() } }
		fetcher.respond = { throw java.io.IOException("connection reset") }

		// when
		val worked = worker.runOnce()

		// then
		val item = row(token)
		assertTrue(worked)
		assertEquals("queued", item["job_status"])
		assertEquals("processing", item["status"])
	}

	@Test
	fun `리스가끝나다시집힌작업이시도한도를넘었을때_처리하면_가져오지않고failed인지`() {
		// given: 처리 중에 워커가 죽어 `running`으로 남은 작업. 이미 한도만큼 시도했다
		val token = newUser()
		saveLink(token, "https://example.com/crash").andExpect { status { isCreated() } }
		jdbc.sql(
			"""
			UPDATE item_jobs j SET status = 'running', attempts = :attempts, locked_at = now() - interval '1 hour'
			FROM items i WHERE i.id = j.item_id AND i.user_id = :userId
			""".trimIndent(),
		).param("attempts", ProcessingWorker.MAX_ATTEMPTS).param("userId", userIdOf(token)).update()
		var fetched = 0
		fetcher.respond = { fetched += 1; FetchResult.Failed("should not fetch") }

		// when
		val worked = worker.runOnce()

		// then
		val item = row(token)
		assertTrue(worked)
		assertEquals(0, fetched)
		assertEquals("failed", item["status"])
		assertEquals("failed", item["job_status"])
		assertFalse(worker.runOnce())
	}

	@Test
	fun `로그인이필요한링크일때_처리하면_요약을부르지않고blocked인지`() {
		// given
		val token = newUser()
		saveLink(token, "https://example.com/members").andExpect { status { isCreated() } }
		fetcher.respond = { FetchResult.Blocked("login_required") }

		// when
		worker.runOnce()

		// then
		val item = row(token)
		assertEquals("blocked", item["status"])
		assertEquals("login_required", item["blocked_reason"])
		assertTrue(summarizer.calls.isEmpty())
	}

	@Test
	fun `본문이빈HTML링크일때_처리하면_blocked_no_text이고가져온제목으로보이고찾아지는지`() {
		// given
		val token = newUser()
		saveLink(token, "https://example.com/app").andExpect { status { isCreated() } }
		fetcher.respond = { FetchResult.Fetched("<title>결제 대시보드</title><div id=\"root\"></div>".toByteArray(), "text/html", "utf-8", false) }

		// when
		worker.runOnce()

		// then
		val item = row(token)
		assertEquals("blocked", item["status"])
		assertEquals("no_text", item["blocked_reason"])
		assertEquals("결제 대시보드", item["title"])
		assertNull(item["list_summary"])
		assertTrue((item["search_text"] as String).contains("결제 대시보드"))
		assertTrue(summarizer.calls.isEmpty())
	}

	@Test
	fun `모델이거절하거나빈요약을줄때_처리하면_failed이고찾기본문은남기는지`() {
		// given
		val token = newUser()
		saveItem(token, """{"kind":"text","text":"첫째 붙여 넣은 글"}""").andExpect { status { isCreated() } }
		saveItem(token, """{"kind":"text","text":"둘째 붙여 넣은 글"}""").andExpect { status { isCreated() } }
		val responses = ArrayDeque(listOf(SummaryResult.Refused("SAFETY"), SummaryResult.Summary(" ", "", emptyList(), null)))
		summarizer.respond = { responses.removeFirst() }

		// when
		worker.runOnce()
		worker.runOnce()

		// then
		listOf(1L, 2L).forEach { number ->
			val item = row(token, number)
			assertEquals("failed", item["status"])
			assertNull(item["handoff_summary"])
			assertTrue((item["search_text"] as String).contains("붙여 넣은 글"))
		}
	}

	@Test
	fun `일시적오류일때_처리하면_미뤄다시넣고시도를다쓰면failed인지`() {
		// given
		val token = newUser()
		saveLink(token, "https://example.com/slow").andExpect { status { isCreated() } }
		fetcher.respond = { FetchResult.Transient("timeout") }

		// when
		worker.runOnce()
		val afterFirst = row(token)
		jdbc.sql("UPDATE item_jobs SET run_at = now(), attempts = :max - 1 WHERE status = 'queued'")
			.param("max", ProcessingWorker.MAX_ATTEMPTS).update()
		worker.runOnce()

		// then
		assertEquals("processing", afterFirst["status"])
		assertEquals("queued", afterFirst["job_status"])
		assertEquals(true, afterFirst["deferred"])
		val afterLast = row(token)
		assertEquals("failed", afterLast["status"])
		assertEquals("failed", afterLast["job_status"])
	}

	@Test
	fun `처리중에자료를버렸을때_처리하면_결과를버리고다시시도하지않는지`() {
		// given
		val token = newUser()
		saveLink(token, "https://example.com/trash").andExpect { status { isCreated() } }
		summarizer.respond = {
			moveToTrash(token, 1)
			summary
		}

		// when
		worker.runOnce()

		// then
		val item = row(token)
		assertNull(item["handoff_summary"])
		assertEquals("processing", item["status"])
		assertEquals("done", item["job_status"])
		assertFalse(worker.runOnce())
	}

	@Test
	fun `휴지통자료의작업일때_집으면_처리하지않고끝내는지`() {
		// given
		val token = newUser()
		saveLink(token, "https://example.com/trashed").andExpect { status { isCreated() } }
		moveToTrash(token, 1)

		// when
		worker.runOnce()

		// then
		val item = row(token)
		assertEquals("received", item["status"])
		assertEquals("done", item["job_status"])
		assertTrue(summarizer.calls.isEmpty())
	}

	private fun restore(token: String, number: Long) {
		mockMvc.post("/items/restore") {
			header("Authorization", "Bearer $token")
			contentType = MediaType.APPLICATION_JSON
			content = """{"numbers":[$number]}"""
		}.andExpect { status { isOk() } }
	}

	private fun itemStatus(token: String): String =
		jdbc.sql("SELECT status FROM items WHERE user_id = :userId AND number = 1")
			.param("userId", userIdOf(token)).query(String::class.java).single()

	/** 자료 1번의 작업을 만든 차례로. */
	private fun jobStatuses(token: String): List<String> =
		jdbc.sql(
			"""
			SELECT j.status FROM item_jobs j JOIN items i ON i.id = j.item_id
			WHERE i.user_id = :userId AND i.number = 1 ORDER BY j.id
			""".trimIndent(),
		).param("userId", userIdOf(token)).query { rs, _ -> rs.getString("status") }.list()

	@Test
	fun `처리전에버려작업이끝난자료일때_되살리면_received로다시기다리다처리되는지`() {
		// given(#411 U18-A-01)
		val token = newUser()
		saveLink(token, "https://example.com/revive-before").andExpect { status { isCreated() } }
		moveToTrash(token, 1)
		worker.runOnce()

		// when
		restore(token, 1)
		val afterRestore = itemStatus(token) to jobStatuses(token)
		worker.runOnce()

		// then
		assertEquals("received" to listOf("done", "queued"), afterRestore)
		assertEquals("ready", itemStatus(token))
		assertEquals(listOf("done", "done"), jobStatuses(token))
	}

	@Test
	fun `처리중에버려결과를버린자료일때_되살리면_received로다시기다리다처리되는지`() {
		// given(#411 U18-A-01)
		val token = newUser()
		saveLink(token, "https://example.com/revive-during").andExpect { status { isCreated() } }
		summarizer.respond = {
			moveToTrash(token, 1)
			summary
		}
		worker.runOnce()
		summarizer.respond = { summary }

		// when
		restore(token, 1)
		val afterRestore = itemStatus(token) to jobStatuses(token)
		worker.runOnce()

		// then
		assertEquals("received" to listOf("done", "queued"), afterRestore)
		assertEquals("ready", itemStatus(token))
	}

	@Test
	fun `워커가휴지통자료의작업을집은뒤되살렸을때_작업을버리면_끝내지않고다시기다리다처리되는지`() {
		// given: 집을 때는 휴지통에 있었고, 되살릴 때는 도는 작업이 남아 새 작업을 넣지 않았다
		val token = newUser()
		saveLink(token, "https://example.com/revive-claimed").andExpect { status { isCreated() } }
		moveToTrash(token, 1)
		val job = queue.claimNext(ProcessingWorker.LEASE, null)!!
		restore(token, 1)

		// when
		queue.discard(job)
		val afterDiscard = jobStatuses(token)
		worker.runOnce()

		// then
		assertTrue(job.inTrash)
		assertEquals(listOf("queued"), afterDiscard)
		assertEquals("ready", itemStatus(token))
	}

	@Test
	fun `다른요청이그자료를되살리고있을때_처리를끝내면_되살리기를기다렸다결과를쓰는지`() {
		// given: 다른 트랜잭션이 휴지통에서 꺼내고 아직 커밋하지 않았다
		val token = newUser()
		saveLink(token, "https://example.com/revive-racing").andExpect { status { isCreated() } }
		val job = queue.claimNext(ProcessingWorker.LEASE, null)!!
		moveToTrash(token, 1)
		val userId = userIdOf(token)
		val restoring = dataSource.connection.apply { autoCommit = false }
		restoring.prepareStatement("UPDATE items SET deleted_at = NULL WHERE user_id = ? AND number = 1").use {
			it.setObject(1, userId)
			it.executeUpdate()
		}

		// when: 끝내기는 되살리기가 커밋할 때까지 기다려야 한다
		val finishing = CompletableFuture.supplyAsync { queue.finish(job, ProcessingOutcome.Blocked("login_required", null)) }
		Thread.sleep(500)
		val finishedBeforeCommit = finishing.isDone
		restoring.commit()
		restoring.close()

		// then
		assertFalse(finishedBeforeCommit)
		assertTrue(finishing.get(10, TimeUnit.SECONDS))
		assertEquals("blocked", itemStatus(token))
	}

	@Test
	fun `오늘이미50건을처리했을때_처리하면_AI를부르지않고failed이며본문은찾기에남는지`() {
		// given
		val token = newUser()
		repeat(ProcessingLimits.DEFAULT_DAILY_LIMIT) {
			saveItem(token, """{"kind":"text","text":"이미 처리한 글 $it"}""").andExpect { status { isCreated() } }
		}
		jdbc.sql(
			"UPDATE item_jobs j SET status = 'done', locked_at = now() FROM items i WHERE i.id = j.item_id AND i.user_id = :userId",
		).param("userId", userIdOf(token)).update()
		saveItem(token, """{"kind":"text","text":"한도 넘은 글"}""").andExpect { status { isCreated() } }

		// when
		worker.runOnce()

		// then
		val item = row(token, ProcessingLimits.DEFAULT_DAILY_LIMIT + 1L)
		assertEquals("failed", item["status"])
		assertTrue((item["search_text"] as String).contains("한도 넘은 글"))
		assertTrue(summarizer.calls.isEmpty())
	}

	@Test
	fun `글자없는이미지일때_처리하면_blocked_no_text이고글자있는이미지는읽은글자로찾는지`() {
		// given
		val token = newUser()
		val png = byteArrayOf(0x89.toByte(), 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1, 2, 3)
		listOf("blank.png", "words.png").forEachIndexed { index, name ->
			val uploadId = upload(token, name, png + byteArrayOf(index.toByte()))
			saveItem(token, """{"kind":"file","uploadId":"$uploadId"}""").andExpect { status { isCreated() } }
		}
		val responses = ArrayDeque(listOf(summary.copy(imageText = ""), summary.copy(imageText = "겨울엔 내 컵")))
		summarizer.respond = { responses.removeFirst() }

		// when
		worker.runOnce()
		worker.runOnce()

		// then
		assertEquals("image/png", summarizer.calls.first().image?.mimeType)
		val blank = row(token, 1)
		assertEquals("blocked", blank["status"])
		assertEquals("no_text", blank["blocked_reason"])
		val words = row(token, 2)
		assertEquals("ready", words["status"])
		assertTrue((words["search_text"] as String).contains("겨울엔 내 컵"))
	}

	@Test
	fun `링크와글자있는이미지와붙여넣은글을처리했을때_처리하면_읽은본문을남기고글자료는text_body만쓰는지`() {
		// given
		val token = newUser()
		saveLink(token, "https://example.com/pay").andExpect { status { isCreated() } }
		val png = byteArrayOf(0x89.toByte(), 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 9)
		val uploadId = upload(token, "words.png", png)
		saveItem(token, """{"kind":"file","uploadId":"$uploadId"}""").andExpect { status { isCreated() } }
		saveItem(token, """{"kind":"text","text":"붙여 넣은 글"}""").andExpect { status { isCreated() } }
		val responses = ArrayDeque(listOf(summary, summary.copy(imageText = "겨울엔 내 컵"), summary))
		summarizer.respond = { responses.removeFirst() }

		// when
		repeat(3) { worker.runOnce() }

		// then
		val link = row(token, 1)
		assertTrue((link["body_text"] as String).contains("포트원 본문"))
		assertEquals((link["body_text"] as String).length, link["body_length"])
		assertEquals(false, link["body_from_image"])
		val image = row(token, 2)
		assertEquals("겨울엔 내 컵", image["body_text"])
		assertEquals(true, image["body_from_image"])
		assertNull(row(token, 3)["body_text"])
	}

	@Test
	fun `본문이LLM상한보다길때_처리하면_앞부분만보내고본문일부만가져옴을붙이는지`() {
		// given
		val token = newUser()
		saveItem(token, """{"kind":"text","text":"${"가".repeat(ProcessingWorker.MAX_LLM_CHARS + 5)}"}""")
			.andExpect { status { isCreated() } }

		// when
		worker.runOnce()

		// then
		assertEquals(ProcessingWorker.MAX_LLM_CHARS, summarizer.calls.single().text?.length)
		assertEquals("본문 일부만 가져옴", row(token)["partial_note"])
	}

	private fun revise(token: String, body: String) = mockMvc.patch("/items/1") {
		header("Authorization", "Bearer $token")
		contentType = MediaType.APPLICATION_JSON
		content = body
	}.andExpect { status { isOk() } }

	private fun userColumns(token: String): Map<String, Any?> =
		jdbc.sql("SELECT user_title, user_summary FROM items WHERE user_id = :userId AND number = 1")
			.param("userId", userIdOf(token)).query().singleRow()

	@Test
	fun `직접고친요약이있을때_워커가다시처리하면_덮어쓰지않는지`() {
		// given
		val token = newUser()
		saveLink(token, "https://example.com/revised").andExpect { status { isCreated() } }
		revise(token, """{"title":"내 제목","summary":"내가 쓴 요약"}""")

		// when
		worker.runOnce()

		// then
		val item = row(token)
		assertEquals("ready", item["status"])
		assertEquals("내 제목", item["title"])
		assertEquals("한 줄 요약", item["list_summary"])
		assertEquals(mapOf("user_title" to "내 제목", "user_summary" to "내가 쓴 요약"), userColumns(token))
		assertTrue((item["search_text"] as String).contains("내가 쓴 요약"))
		listItems(token).andExpect {
			jsonPath("$.items[0].listSummary") { value("내가 쓴 요약") }
			jsonPath("$.items[0].summarySource") { value("user") }
		}
	}

	@Test
	fun `태그를지웠을때_다시처리해도_다시붙지않는지`() {
		// given
		val token = newUser()
		saveLink(token, "https://example.com/tags").andExpect { status { isCreated() } }
		revise(token, """{"removeTags":["결제"]}""")

		// when
		worker.runOnce()

		// then
		assertEquals("위젯", row(token)["tags"])
	}
}
