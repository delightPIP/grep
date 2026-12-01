package com.unwrap.grep.features.archive.item.domain

import org.assertj.core.api.Assertions.assertThat
import org.junit.jupiter.api.Test
import java.net.URI
import java.time.Duration

class StorageWarmupTest {

	private class RecordingStorage(private val fails: Boolean = false) : ObjectStorage {
		val presigned = mutableListOf<String>()
		val read = mutableListOf<String>()

		override fun presignPut(objectPath: String, expiresIn: Duration): URI {
			presigned += objectPath
			if (fails) error("저장소에 닿지 못함")
			return URI("https://storage.test/$objectPath")
		}

		override fun presignGet(objectPath: String, expiresIn: Duration, responseContentType: String?): URI = error("쓰지 않음")

		override fun put(objectPath: String, bytes: ByteArray, contentType: String) = error("쓰지 않음")

		override fun read(objectPath: String, maxBytes: Long): StoredObject? {
			read += objectPath
			if (fails) error("저장소에 닿지 못함")
			return null
		}

		override fun delete(objectPath: String) = error("쓰지 않음")
	}

	@Test
	fun `서버가떴을때_데우면_업로드주소발급과파일읽기를한번씩하는지`() {
		// given: 첫 파일 저장이 S3 클라이언트 준비로 10초를 넘겨 `응답 없음`이 됐다
		val storage = RecordingStorage()

		// when
		StorageWarmup(storage).run()

		// then
		assertThat(storage.presigned).hasSize(1)
		assertThat(storage.read).hasSize(1)
		assertThat(storage.read.single()).startsWith("warmup/")
	}

	@Test
	fun `저장소에닿지못할때_데우면_예외없이끝나는지`() {
		// given: 데우기는 서버 시작을 막지 않는다
		val storage = RecordingStorage(fails = true)

		// when
		StorageWarmup(storage).run()

		// then
		assertThat(storage.presigned).hasSize(1)
		assertThat(storage.read).hasSize(1)
	}
}
