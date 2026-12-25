package com.unwrap.grep.feature.share.adapter

import android.content.Context
import androidx.work.BackoffPolicy
import androidx.work.Constraints
import androidx.work.Data
import androidx.work.NetworkType
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.workDataOf
import java.io.File
import java.util.UUID
import java.util.concurrent.TimeUnit

/** 공유로 받은 것 한 건. 파일은 받는 화면이 앱 캐시로 복사한 경로다(보내는 앱의 URI 권한은 화면이 닫히면 끝난다). */
sealed interface ShareItem {
    data class Link(val url: String) : ShareItem
    data class Text(val text: String) : ShareItem
    data class File(val path: String, val name: String, val size: Long) : ShareItem
}

/** 작업자가 Swift 포트를 설치할 때 쓰는 값. 앱(`MainActivity`)과 같은 서버·인증 설정이다. */
data class ShareRuntimeConfig(
    val apiBaseUrl: String,
    val supabaseUrl: String,
    val supabaseAnonKey: String,
)

/**
 * 공유 저장 대기열(ADR-AND-001 결정 2). 망이 붙어 있을 때만 돌고, 오프라인이면 쌓였다가 붙으면 올린다.
 * 같은 링크 판정과 저장은 서버가 하고, 다시 올려도 같은 멱등키라 두 번 저장하지 않는다.
 */
object ShareQueue {
    const val TAG = "grep-share"

    /**
     * 대기열에 넣고 작업 id를 돌려준다. 받는 화면이 이 id로 결과를 지켜본다.
     * `owner`는 넣는 순간 로그인한 계정(MOB-003 규칙 1: 로그인 전이면 넣지 않는다). 작업자는 실행할 때 같은 계정인지 본다.
     */
    fun enqueue(context: Context, item: ShareItem, config: ShareRuntimeConfig, owner: String): UUID = enqueue(
        context,
        inputData(item, config, idempotencyKey = UUID.randomUUID().toString(), owner = owner, cacheDir = context.cacheDir),
    )

    /** 이미 만든 입력을 그대로 넣는다. 멱등키도 같아서 앞 시도가 서버에 닿았어도 두 번 저장하지 않는다. */
    internal fun enqueue(context: Context, input: Data): UUID {
        val request = OneTimeWorkRequestBuilder<ShareSaveWorker>()
            .setInputData(input)
            .setConstraints(Constraints.Builder().setRequiredNetworkType(NetworkType.CONNECTED).build())
            .setBackoffCriteria(BackoffPolicy.EXPONENTIAL, BACKOFF_SECONDS, TimeUnit.SECONDS)
            .addTag(TAG)
            .build()
        WorkManager.getInstance(context).enqueue(request)
        return request.id
    }

    /** 이 기기의 공유 작업을 모두 취소한다(MOB-003 규칙 7). */
    fun cancelAll(context: Context) {
        WorkManager.getInstance(context).cancelAllWorkByTag(TAG)
    }

    /**
     * 작업 입력. 멱등키는 넣을 때 한 번 만들고 다시 올릴 때도 같다.
     * WorkManager 입력은 직렬화 크기가 10,240바이트를 넘으면 예외라, 긴 글은 파일처럼 캐시에 두고 경로만 싣는다(#400).
     */
    internal fun inputData(
        item: ShareItem,
        config: ShareRuntimeConfig,
        idempotencyKey: String,
        owner: String,
        cacheDir: File,
    ): Data {
        val textFile = (item as? ShareItem.Text)
            ?.takeIf { it.text.toByteArray(Charsets.UTF_8).size > INLINE_TEXT_MAX_BYTES }
            ?.let { writeTextToCache(it.text, cacheDir) }
        val (kind, value, name, size) = when (item) {
            is ShareItem.Link -> ShareInput("link", item.url, "", 0L)
            is ShareItem.Text -> ShareInput("text", textFile?.path ?: item.text, "", 0L)
            is ShareItem.File -> ShareInput("file", item.path, item.name, item.size)
        }
        return workDataOf(
            KEY_KIND to kind,
            KEY_VALUE to value,
            KEY_TEXT_IN_FILE to (textFile != null),
            KEY_FILE_NAME to name,
            KEY_FILE_SIZE to size,
            KEY_IDEMPOTENCY to idempotencyKey,
            KEY_API_BASE_URL to config.apiBaseUrl,
            KEY_SUPABASE_URL to config.supabaseUrl,
            KEY_SUPABASE_ANON_KEY to config.supabaseAnonKey,
            KEY_OWNER to owner,
            KEY_LABEL to shareItemLabel(item),
        )
    }

    /** 글 입력의 본문. 긴 글은 캐시 파일에서 읽는다. 파일이 사라졌으면 null이다. */
    internal fun textValue(input: Data): String? {
        val value = input.getString(KEY_VALUE) ?: return null
        if (!input.getBoolean(KEY_TEXT_IN_FILE, false)) return value
        return runCatching { File(value).readText(Charsets.UTF_8) }.getOrNull()
    }

    /** 입력이 캐시에 둔 파일(공유한 파일, 긴 글). 없으면 null. */
    internal fun cachedFile(input: Data): File? {
        val value = input.getString(KEY_VALUE) ?: return null
        val isInFile = input.getString(KEY_KIND) == "file" || input.getBoolean(KEY_TEXT_IN_FILE, false)
        return if (isInFile) File(value) else null
    }

    private fun writeTextToCache(text: String, cacheDir: File): File {
        val dir = File(cacheDir, ShareAccount.SHARE_CACHE_DIR).apply { mkdirs() }
        return File(dir, "${UUID.randomUUID()}.txt").apply { writeText(text, Charsets.UTF_8) }
    }

    private data class ShareInput(val kind: String, val value: String, val name: String, val size: Long)

    private const val BACKOFF_SECONDS = 30L

    /** 이보다 큰 글은 입력에 싣지 않는다. 설정값·멱등키·이름표가 쓸 자리를 남긴다. */
    private const val INLINE_TEXT_MAX_BYTES = 4_096
    internal const val KEY_KIND = "kind"
    internal const val KEY_VALUE = "value"
    internal const val KEY_TEXT_IN_FILE = "textInFile"
    internal const val KEY_FILE_NAME = "fileName"
    internal const val KEY_FILE_SIZE = "fileSize"
    internal const val KEY_IDEMPOTENCY = "idempotencyKey"
    internal const val KEY_API_BASE_URL = "apiBaseUrl"
    internal const val KEY_SUPABASE_URL = "supabaseUrl"
    internal const val KEY_SUPABASE_ANON_KEY = "supabaseAnonKey"
    internal const val KEY_OWNER = "owner"
    internal const val KEY_LABEL = "label"
}
