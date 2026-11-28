package com.unwrap.grep.features.archive.config

import com.unwrap.grep.features.archive.item.domain.ObjectStorage
import com.unwrap.grep.features.archive.item.domain.StorageWarmup
import org.springframework.boot.context.event.ApplicationReadyEvent
import org.springframework.context.event.EventListener
import org.springframework.stereotype.Component

/** 서버가 요청을 받기 시작한 뒤 저장소를 데운다. 따로 돌려 시작 신호를 늦추지 않는다. */
@Component
class StorageWarmupOnReady(private val storage: ObjectStorage) {
	@EventListener(ApplicationReadyEvent::class)
	fun warmUp() {
		Thread.ofVirtual().name("storage-warmup").start { StorageWarmup(storage).run() }
	}
}
