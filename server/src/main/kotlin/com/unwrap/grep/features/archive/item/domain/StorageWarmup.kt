package com.unwrap.grep.features.archive.item.domain

import org.slf4j.LoggerFactory
import java.time.Duration

/**
 * 서버가 뜰 때 파일 저장 경로의 저장소 호출(업로드 주소 발급, 원본 읽기)을 한 번 미리 해 둔다.
 * 느린 무료 인스턴스에서는 S3 클라이언트를 처음 쓰는 요청이 10초(COM-010)를 넘겨, 저장은 됐는데 웹이 `응답 없음`으로 끝났다.
 * 실패해도 서버 시작을 막지 않는다. 없는 경로를 읽으므로 저장소에 아무것도 남기지 않는다.
 */
class StorageWarmup(private val storage: ObjectStorage) {
	private val log = LoggerFactory.getLogger(javaClass)

	fun run() {
		val started = System.nanoTime()
		runCatching { storage.presignPut(WARMUP_PATH, Duration.ofMinutes(1)) }
			.onFailure { log.warn("저장소 데우기(업로드 주소) 실패: {}", it.message) }
		runCatching { storage.read(WARMUP_PATH, 1) }
			.onFailure { log.warn("저장소 데우기(읽기) 실패: {}", it.message) }
		log.info("저장소 데우기 끝: {}ms", (System.nanoTime() - started) / 1_000_000)
	}

	private companion object {
		const val WARMUP_PATH = "warmup/none"
	}
}
