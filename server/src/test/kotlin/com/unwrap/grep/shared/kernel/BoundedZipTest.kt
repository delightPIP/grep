package com.unwrap.grep.shared.kernel

import java.io.ByteArrayOutputStream
import java.util.zip.ZipEntry
import java.util.zip.ZipException
import java.util.zip.ZipOutputStream
import kotlin.test.Test
import kotlin.test.assertContentEquals
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNull

/** ZIP을 훑을 때 풀리는 양과 항목 수의 상한. 올린 파일은 20MB까지지만(COM-004) 풀면 훨씬 커질 수 있다. */
class BoundedZipTest {

	private fun zip(vararg entries: Pair<String, ByteArray>): ByteArray {
		val out = ByteArrayOutputStream()
		ZipOutputStream(out).use { zip ->
			entries.forEach { (name, content) ->
				zip.putNextEntry(ZipEntry(name))
				zip.write(content)
				zip.closeEntry()
			}
		}
		return out.toByteArray()
	}

	@Test
	fun `풀면상한을넘는항목이있을때_이름을훑으면_끝까지풀지않고멈추는지`() {
		// given: 압축하면 작지만 풀면 1MB인 항목
		val bytes = zip("padding.bin" to ByteArray(1024 * 1024), "word/document.xml" to "<x/>".toByteArray())

		// when / then
		assertFailsWith<ZipException> { BoundedZip.entryNames(bytes, maxInflatedBytes = 64 * 1024) }
	}

	@Test
	fun `찾는이름이큰항목보다앞에있을때_거기서멈추게훑으면_뒤항목을풀지않는지`() {
		// given
		val bytes = zip("word/document.xml" to "<x/>".toByteArray(), "padding.bin" to ByteArray(1024 * 1024))

		// when
		val names = BoundedZip.entryNames(bytes, maxInflatedBytes = 64 * 1024) { it == "word/document.xml" }

		// then
		assertEquals(listOf("word/document.xml"), names)
	}

	@Test
	fun `항목수가상한을넘을때_이름을훑으면_멈추는지`() {
		// given
		val bytes = zip(*Array(5) { "file$it.txt" to "x".toByteArray() })

		// when / then
		assertFailsWith<ZipException> { BoundedZip.entryNames(bytes, maxEntries = 4) }
		assertEquals(5, BoundedZip.entryNames(bytes, maxEntries = 5).size)
	}

	@Test
	fun `항목하나를읽을때_읽으면_그항목만상한까지주고없으면null인지`() {
		// given
		val bytes = zip("a.txt" to "첫째".toByteArray(), "b.txt" to "0123456789".toByteArray())

		// when
		val whole = BoundedZip.read(bytes, "a.txt", maxBytes = 100)
		val capped = BoundedZip.read(bytes, "b.txt", maxBytes = 4)
		val missing = BoundedZip.read(bytes, "c.txt", maxBytes = 100)

		// then
		assertContentEquals("첫째".toByteArray(), whole)
		assertContentEquals("0123".toByteArray(), capped)
		assertNull(missing)
	}

	@Test
	fun `찾는항목앞에풀면상한을넘는항목이있을때_읽으면_멈추는지`() {
		// given
		val bytes = zip("padding.bin" to ByteArray(1024 * 1024), "word/document.xml" to "<x/>".toByteArray())

		// when / then
		assertFailsWith<ZipException> { BoundedZip.read(bytes, "word/document.xml", maxBytes = 100, maxInflatedBytes = 64 * 1024) }
	}
}
