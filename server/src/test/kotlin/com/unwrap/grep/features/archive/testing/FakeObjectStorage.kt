package com.unwrap.grep.features.archive.testing

import com.unwrap.grep.features.archive.item.domain.ObjectStorage
import com.unwrap.grep.features.archive.item.domain.StoredObject
import org.springframework.boot.test.context.TestConfiguration
import org.springframework.context.annotation.Bean
import org.springframework.context.annotation.Primary
import java.net.URI
import java.time.Duration
import java.util.concurrent.ConcurrentHashMap

/** 메모리 스토리지. 클라이언트의 서명 URL PUT도 [put]으로 흉내 낸다. */
class FakeObjectStorage : ObjectStorage {
	private val objects = ConcurrentHashMap<String, ByteArray>()
	private val contentTypes = ConcurrentHashMap<String, String>()

	override fun put(objectPath: String, bytes: ByteArray, contentType: String) {
		objects[objectPath] = bytes
		contentTypes[objectPath] = contentType
	}

	fun contentTypeOf(objectPath: String): String? = contentTypes[objectPath]

	fun exists(objectPath: String): Boolean = objects.containsKey(objectPath)

	fun paths(): Set<String> = objects.keys.toSet()

	override fun presignPut(objectPath: String, expiresIn: Duration): URI =
		URI("https://storage.test/items/$objectPath?expires=${expiresIn.seconds}")

	override fun presignGet(objectPath: String, expiresIn: Duration, responseContentType: String?): URI {
		val type = responseContentType?.let { "&type=" + it.replace(" ", "%20") } ?: ""
		return URI("https://storage.test/items/$objectPath?get&expires=${expiresIn.seconds}$type")
	}

	override fun read(objectPath: String, maxBytes: Long): StoredObject? {
		val bytes = objects[objectPath] ?: return null
		return if (bytes.size > maxBytes) StoredObject.TooLarge(bytes.size.toLong()) else StoredObject.Content(bytes)
	}

	/** 여기 넣은 경로는 delete가 실패한다. 저장소 장애를 흉내 낸다. */
	val failingDeletes: MutableSet<String> = ConcurrentHashMap.newKeySet()

	override fun delete(objectPath: String) {
		if (objectPath in failingDeletes) error("저장소 삭제 실패: $objectPath")
		objects.remove(objectPath)
		contentTypes.remove(objectPath)
	}
}

@TestConfiguration(proxyBeanMethods = false)
class FakeObjectStorageConfiguration {
	@Bean
	@Primary
	fun fakeObjectStorage(): FakeObjectStorage = FakeObjectStorage()
}
