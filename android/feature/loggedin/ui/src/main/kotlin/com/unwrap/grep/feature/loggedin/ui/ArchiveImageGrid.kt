package com.unwrap.grep.feature.loggedin.ui

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.util.LruCache
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.produceState
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.net.HttpURLConnection
import java.net.URL

/** 형식 이미지 묶음만 격자로 그린다(웹 `ImageGrid`, iOS #310과 같다). */
internal fun isArchiveImageGrid(filter: ArchiveFilterValue): Boolean =
    filter is ArchiveFilterValue.Auto && filter.group == "format" && filter.value == "image"

/** 격자 한 줄의 칸 수(iOS·웹 휴대폰 폭과 같은 3열). */
internal const val ARCHIVE_GRID_COLUMNS = 3

/**
 * 격자 한 줄. 칸 그림은 목록의 `previewUrl`(#305)이고, 없거나 못 불러오면 `이미지` 자리표시다.
 * 오른쪽 위 체크는 고르기, 그림·제목은 열기(웹 `ImageGrid`와 같은 명령).
 */
@Composable
internal fun ArchiveImageGridRow(
    rows: List<ArchiveItemRow>,
    onTogglePick: (Int) -> Unit,
    onOpen: (Int) -> Unit,
    onThumbnailFailed: () -> Unit = {},
) {
    Row(modifier = Modifier.fillMaxWidth().padding(vertical = 3.dp), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
        rows.forEach { row ->
            ArchiveImageCell(
                row = row,
                onTogglePick = onTogglePick,
                onOpen = onOpen,
                onThumbnailFailed = onThumbnailFailed,
                modifier = Modifier.weight(1f),
            )
        }
        repeat(ARCHIVE_GRID_COLUMNS - rows.size) { Spacer(modifier = Modifier.weight(1f)) }
    }
}

@Composable
private fun ArchiveImageCell(
    row: ArchiveItemRow,
    onTogglePick: (Int) -> Unit,
    onOpen: (Int) -> Unit,
    onThumbnailFailed: () -> Unit = {},
    modifier: Modifier = Modifier,
) {
    val shape = RoundedCornerShape(4.dp)
    Column(modifier = modifier.testTag("archiveGridCell_${row.number}"), verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .aspectRatio(1f)
                .clip(shape)
                .background(LoggedInPalette.SurfaceRaised)
                .border(if (row.isPicked) 2.dp else 1.dp, if (row.isPicked) LoggedInPalette.Prompt else LoggedInPalette.Line, shape)
                .clickable(role = Role.Button, onClickLabel = "자세히 보기") { onOpen(row.number) }
                .semantics { contentDescription = row.title },
        ) {
            // `produceState`는 키가 바뀌어도 앞 값을 쥐고 있다. 같은 칸에 다른 자료가 오면 앞 그림을 먼저 비운다.
            val bitmap by produceState<ImageBitmap?>(initialValue = ArchiveThumbnails.cached(row.previewUrl), row.previewUrl) {
                value = ArchiveThumbnails.cached(row.previewUrl)
                if (value == null && row.previewUrl != null) {
                    val loaded = ArchiveThumbnails.load(row.previewUrl)
                    value = loaded
                    if (loaded == null) onThumbnailFailed()
                }
            }
            val image = bitmap
            if (image != null) {
                Image(bitmap = image, contentDescription = null, contentScale = ContentScale.Crop, modifier = Modifier.fillMaxSize())
            } else {
                MonoText("이미지", LoggedInPalette.InkMuted, size = 12, modifier = Modifier.align(Alignment.Center))
            }
            GridCheck(row = row, onToggle = { onTogglePick(row.number) }, modifier = Modifier.align(Alignment.TopEnd))
        }
        Text(
            text = "${row.number} ${row.title}",
            color = if (row.isPicked) LoggedInPalette.Command else LoggedInPalette.Ink,
            fontSize = 12.sp,
            fontWeight = if (row.isPicked) FontWeight.Bold else FontWeight.Normal,
            maxLines = 1,
            modifier = Modifier
                .fillMaxWidth()
                .heightIn(min = 24.dp)
                .clickable { onOpen(row.number) }
                .clearAndSetSemantics {},
        )
        // U8-B2-05: 이미지 격자 타일에도 처리 상태와 태그를 표시한다.
        val tail = archiveRowTail(row)
        if (tail != null) {
            MonoText(
                text = tail.text.removePrefix(" · "),
                color = if (tail.isWarning) LoggedInPalette.Notice else LoggedInPalette.InkMuted,
                size = 11,
            )
        }
    }
}

/** 칸 오른쪽 위 체크. 터치 목표 44dp. */
@Composable
private fun GridCheck(row: ArchiveItemRow, onToggle: () -> Unit, modifier: Modifier = Modifier) {
    val boxShape = RoundedCornerShape(3.dp)
    Box(
        modifier = modifier
            .size(44.dp)
            .clickable(onClick = onToggle)
            .clearAndSetSemantics {
                contentDescription = "${if (row.isPicked) "선택 해제" else "고르기"}: ${row.title}"
                role = Role.Checkbox
                selected = row.isPicked
            }
            .testTag("archiveCheck_${row.number}"),
        contentAlignment = Alignment.Center,
    ) {
        Box(
            modifier = Modifier
                .size(20.dp)
                .clip(boxShape)
                .background(if (row.isPicked) LoggedInPalette.Prompt else LoggedInPalette.Surface.copy(alpha = 0.7f))
                .border(1.5.dp, if (row.isPicked) LoggedInPalette.Prompt else LoggedInPalette.Line, boxShape),
            contentAlignment = Alignment.Center,
        ) {
            if (row.isPicked) Text("✓", color = LoggedInPalette.Surface, fontSize = 12.sp, fontWeight = FontWeight.Bold)
        }
    }
}

/**
 * 격자 칸 그림을 받아 작게 줄여 둔다. 주소는 서명 URL(10분)이라 주소마다 따로 둔다. 못 받으면 null(자리표시).
 * shortcut: 플랫폼 기본(`HttpURLConnection`·`BitmapFactory`)만 쓰고 디스크 캐시는 없다. 격자가 커지거나 다른 화면도 그림을 쓰면 이미지 라이브러리로 바꾼다.
 */
private object ArchiveThumbnails {
    private const val TARGET_PX = 360
    private const val THUMBNAIL_MAX_PIXELS = 4_000_000L
    private const val TIMEOUT_MS = 10_000
    private const val CACHE_BYTES = 16 * 1024 * 1024

    private val cache = object : LruCache<String, ImageBitmap>(CACHE_BYTES) {
        override fun sizeOf(key: String, value: ImageBitmap): Int = value.width * value.height * 4
    }

    fun cached(url: String?): ImageBitmap? = url?.let { cache.get(it) }

    suspend fun load(url: String?): ImageBitmap? {
        if (url == null || !url.startsWith("https://")) return null
        cache.get(url)?.let { return it }
        return withContext(Dispatchers.IO) {
            runCatching { fetch(url) }.getOrNull()?.asImageBitmap()?.also { cache.put(url, it) }
        }
    }

    private fun fetch(url: String): Bitmap? {
        val bytes = (URL(url).openConnection() as HttpURLConnection).run {
            connectTimeout = TIMEOUT_MS
            readTimeout = TIMEOUT_MS
            try {
                if (responseCode != HttpURLConnection.HTTP_OK) return null
                inputStream.use { it.readBytes() }
            } finally {
                disconnect()
            }
        }
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
        var sample = 1
        while (bounds.outWidth / (sample * 2) >= TARGET_PX && bounds.outHeight / (sample * 2) >= TARGET_PX) sample *= 2
        // 세로·가로로 아주 긴 그림은 한쪽이 칸보다 작아져도 픽셀 수가 상한 안에 들 때까지 더 줄인다.
        while ((bounds.outWidth / sample).toLong() * (bounds.outHeight / sample) > THUMBNAIL_MAX_PIXELS) sample *= 2
        return BitmapFactory.decodeByteArray(bytes, 0, bytes.size, BitmapFactory.Options().apply { inSampleSize = sample })
    }
}
