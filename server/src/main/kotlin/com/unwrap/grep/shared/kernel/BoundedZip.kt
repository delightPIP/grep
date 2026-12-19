package com.unwrap.grep.shared.kernel

import java.io.ByteArrayInputStream
import java.util.zip.ZipException
import java.util.zip.ZipInputStream

/**
 * ZIP을 앞에서부터 훑되 풀리는 양과 항목 수에 상한을 둔다.
 * [ZipInputStream]은 앞 항목을 다 풀어야 다음 항목으로 넘어간다. 상한이 없으면 작게 압축한 큰 항목 하나가 스레드를 오래 묶는다.
 * 상한을 넘으면 [ZipException]을 던진다.
 */
object BoundedZip {
	/** 훑는 동안 풀 수 있는 바이트(개발자 값). 올린 파일 상한 20MB(COM-004)의 5배. */
	const val MAX_INFLATED_BYTES = 100L * 1024 * 1024

	/** 훑을 항목 수(개발자 값). */
	const val MAX_ENTRIES = 10_000

	private const val BUFFER_BYTES = 64 * 1024

	/** 항목 이름을 앞에서부터 모은다. [stopAt]이 참인 이름을 만나면 그 이름까지만 돌려준다. */
	fun entryNames(
		bytes: ByteArray,
		maxInflatedBytes: Long = MAX_INFLATED_BYTES,
		maxEntries: Int = MAX_ENTRIES,
		stopAt: (String) -> Boolean = { false },
	): List<String> {
		val names = mutableListOf<String>()
		walk(bytes, maxInflatedBytes, maxEntries) { name, _ ->
			names += name
			stopAt(name)
		}
		return names
	}

	/** [name] 항목의 내용을 [maxBytes]까지 읽는다. 없으면 null. */
	fun read(
		bytes: ByteArray,
		name: String,
		maxBytes: Int,
		maxInflatedBytes: Long = MAX_INFLATED_BYTES,
		maxEntries: Int = MAX_ENTRIES,
	): ByteArray? {
		var content: ByteArray? = null
		walk(bytes, maxInflatedBytes, maxEntries) { entryName, zip ->
			if (entryName == name) content = zip.readNBytes(maxBytes)
			content != null
		}
		return content
	}

	/** [visit]가 참을 돌려주면 멈춘다. 넘어가는 항목은 상한을 세며 직접 읽어 넘긴다. */
	private fun walk(bytes: ByteArray, maxInflatedBytes: Long, maxEntries: Int, visit: (String, ZipInputStream) -> Boolean) {
		ZipInputStream(ByteArrayInputStream(bytes)).use { zip ->
			val buffer = ByteArray(BUFFER_BYTES)
			var inflated = 0L
			var entries = 0
			while (true) {
				val entry = zip.nextEntry ?: return
				entries += 1
				if (entries > maxEntries) throw ZipException("zip has more than $maxEntries entries")
				if (visit(entry.name, zip)) return
				while (true) {
					val read = zip.read(buffer)
					if (read < 0) break
					inflated += read
					if (inflated > maxInflatedBytes) throw ZipException("zip inflates past $maxInflatedBytes bytes")
				}
			}
		}
	}
}
