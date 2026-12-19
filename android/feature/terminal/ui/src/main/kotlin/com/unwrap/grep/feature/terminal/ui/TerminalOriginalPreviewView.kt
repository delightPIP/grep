package com.unwrap.grep.feature.terminal.ui

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Color as AndroidColor
import android.graphics.pdf.PdfRenderer
import android.os.ParcelFileDescriptor
import androidx.compose.foundation.Image
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.produceState
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.File
import java.net.HttpURLConnection
import java.net.URL

/** 받는 중·그림·실패. */
private sealed interface PreviewLoad {
    data object Loading : PreviewLoad
    data class Ready(val image: ImageBitmap) : PreviewLoad
    data object Failed : PreviewLoad
}

/**
 * 자세히 보기 원본 미리보기(ARC-011 규칙 9, iOS #299와 같다). 이미지는 미리보기 그림, PDF는 원본을 받아 첫 쪽을 그린다.
 * 받지 못하면 `미리보기 못 그림` 한 줄을 보이고, 원본은 아래 `원본 열기`로 연다. 높이는 240dp까지.
 */
@Composable
internal fun TerminalOriginalPreviewView(preview: TerminalOriginalPreview) {
    val context = LocalContext.current
    val load by produceState<PreviewLoad>(PreviewLoad.Loading, preview) {
        value = OriginalPreviewLoader.load(context, preview)?.let { PreviewLoad.Ready(it) } ?: PreviewLoad.Failed
    }
    when (val state = load) {
        PreviewLoad.Loading -> Row(modifier = Modifier.padding(vertical = 8.dp), verticalAlignment = Alignment.CenterVertically) {
            CircularProgressIndicator(color = PromptColor, strokeWidth = 2.dp, modifier = Modifier.size(16.dp))
        }
        is PreviewLoad.Ready -> Image(
            bitmap = state.image,
            contentDescription = if (preview is TerminalOriginalPreview.PdfFirstPage) "PDF 첫 쪽 미리보기" else "원본 미리보기",
            contentScale = ContentScale.Fit,
            alignment = Alignment.CenterStart,
            // 테두리가 그림에 붙도록 그림 비율로 크기를 잡는다(높이 240dp까지, 폭은 화면까지).
            modifier = Modifier
                .heightIn(max = MAX_HEIGHT)
                .aspectRatio(state.image.width.toFloat() / state.image.height.coerceAtLeast(1), matchHeightConstraintsFirst = true)
                .clip(RoundedCornerShape(4.dp))
                .border(1.dp, LineColor, RoundedCornerShape(4.dp))
                .testTag("detailOriginalPreview"),
        )
        PreviewLoad.Failed -> TerminalTextLine(TerminalEntryUi.TextLine(TerminalTone.MUTED, "·", "미리보기 못 그림"))
    }
}

private val MAX_HEIGHT = 240.dp

private const val TARGET_WIDTH_PX = 1080

/** 미리보기 비트맵 픽셀 상한. ARGB 4바이트로 약 64MB라 그리기 단계의 큰 비트맵 오류(약 100MB) 아래다. */
internal const val PREVIEW_MAX_PIXELS = 16_000_000L

/**
 * `inSampleSize`. 폭을 [TARGET_WIDTH_PX] 아래로 내리지 않는 만큼 줄이고, 세로로 아주 긴 그림은 픽셀 수가
 * [PREVIEW_MAX_PIXELS] 안에 들 때까지 더 줄인다.
 */
internal fun previewSampleSize(width: Int, height: Int): Int {
    var sample = 1
    while (width / (sample * 2) >= TARGET_WIDTH_PX) sample *= 2
    while ((width / sample).toLong() * (height / sample) > PREVIEW_MAX_PIXELS) sample *= 2
    return sample
}

/**
 * 원본 미리보기를 받아 그린다. 주소는 서명 URL(10분)이라 매번 받는다.
 * shortcut: 플랫폼 기본(`HttpURLConnection`·`BitmapFactory`·`PdfRenderer`)만 쓰고 캐시는 없다. 보관함 격자 로더(`:feature:loggedin:ui`)와
 * 받는 코드가 겹친다. 그림을 쓰는 화면이 더 늘면 공용 모듈이나 이미지 라이브러리로 모은다.
 */
private object OriginalPreviewLoader {
    private const val TIMEOUT_MS = 15_000

    suspend fun load(context: Context, preview: TerminalOriginalPreview): ImageBitmap? = withContext(Dispatchers.IO) {
        runCatching {
            when (preview) {
                is TerminalOriginalPreview.Image -> download(preview.url)?.let(::decodeScaled)
                is TerminalOriginalPreview.PdfFirstPage -> download(preview.url)?.let { renderFirstPage(context, it) }
            }
        }.getOrNull()?.asImageBitmap()
    }

    private fun download(url: String): ByteArray? {
        if (!url.startsWith("https://")) return null
        val connection = URL(url).openConnection() as HttpURLConnection
        connection.connectTimeout = TIMEOUT_MS
        connection.readTimeout = TIMEOUT_MS
        return try {
            if (connection.responseCode != HttpURLConnection.HTTP_OK) null else connection.inputStream.use { it.readBytes() }
        } finally {
            connection.disconnect()
        }
    }

    private fun decodeScaled(bytes: ByteArray): Bitmap? {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
        val sample = previewSampleSize(bounds.outWidth, bounds.outHeight)
        return BitmapFactory.decodeByteArray(bytes, 0, bytes.size, BitmapFactory.Options().apply { inSampleSize = sample })
    }

    /** `PdfRenderer`는 파일만 받으므로 캐시에 잠깐 두고 첫 쪽을 그린 뒤 지운다. */
    private fun renderFirstPage(context: Context, bytes: ByteArray): Bitmap? {
        val file = File.createTempFile("detail-preview", ".pdf", context.cacheDir)
        try {
            file.writeBytes(bytes)
            ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY).use { descriptor ->
                PdfRenderer(descriptor).use { renderer ->
                    if (renderer.pageCount == 0) return null
                    renderer.openPage(0).use { page ->
                        val width = minOf(TARGET_WIDTH_PX, page.width * 2)
                        val height = (width.toFloat() * page.height / page.width).toInt().coerceAtLeast(1)
                        val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
                        bitmap.eraseColor(AndroidColor.WHITE)
                        page.render(bitmap, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                        return bitmap
                    }
                }
            }
        } finally {
            file.delete()
        }
    }
}
