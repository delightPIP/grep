package com.unwrap.grep.feature.share.adapter

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import java.io.File

/** 세션이 사라져 보존한 공유(MOB-003 규칙 9). */
class ShareHeldStoreTest {
    @get:Rule
    val temp = TemporaryFolder()

    private val config = ShareRuntimeConfig("https://api", "https://sb", "anon")

    private fun held(workId: String, item: ShareItem, owner: String) = HeldShare(
        workId,
        ShareQueue.inputData(item, config, idempotencyKey = "key-$workId", owner = owner, directory = temp.root),
    )

    @Test
    fun 공유를보존할때_저장했다읽으면_멱등키와계정과파일크기까지작업입력이그대로인지() {
        // given: 파일 크기는 Int 범위 안에서도 Long으로 되돌아와야 한다
        val shares = listOf(
            held("1", ShareItem.Link("https://a.com"), "user-1"),
            held("2", ShareItem.File("/c/share/1-a.pdf", "a.pdf", 10), "user-1"),
            held("3", ShareItem.Text("가".repeat(5_000)), "user-1"),
        )

        // when
        val decoded = decodeHeldShares(encodeHeldShares(shares))

        // then
        assertEquals(shares, decoded)
        assertEquals(10L, decoded[1].input.getLong(ShareQueue.KEY_FILE_SIZE, 0L))
        assertEquals("key-2", decoded[1].input.getString(ShareQueue.KEY_IDEMPOTENCY))
    }

    @Test
    fun 보존한것이없거나깨졌을때_읽으면_빈목록인지() {
        // given & when & then
        assertEquals(emptyList<HeldShare>(), decodeHeldShares(null))
        assertEquals(emptyList<HeldShare>(), decodeHeldShares("깨진 값"))
    }

    @Test
    fun 다시로그인했을때_보존한것을나누면_같은계정것만올리고다른계정것은버릴쪽인지() {
        // given
        val mine = held("1", ShareItem.Link("https://a.com"), "user-1")
        val others = held("2", ShareItem.Link("https://b.com"), "user-2")

        // when
        val split = splitHeldShares(listOf(mine, others), current = "user-1")

        // then
        assertEquals(listOf(mine) to listOf(others), split)
    }

    @Test
    fun 작업입력일때_받아둔파일을찾으면_파일과긴글만경로를돌려주는지() {
        // given
        val file = held("1", ShareItem.File("/c/share/1-a.pdf", "a.pdf", 10), "user-1").input
        val longText = held("2", ShareItem.Text("가".repeat(5_000)), "user-1").input
        val link = held("3", ShareItem.Link("https://a.com"), "user-1").input
        val shortText = held("4", ShareItem.Text("메모"), "user-1").input

        // when & then
        assertEquals(File("/c/share/1-a.pdf"), ShareQueue.storedFile(file))
        assertEquals("가".repeat(5_000), ShareQueue.storedFile(longText)?.readText())
        assertNull(ShareQueue.storedFile(link))
        assertNull(ShareQueue.storedFile(shortText))
    }
}
