package com.unwrap.grep.feature.share.adapter

import android.content.Context
import androidx.work.CoroutineWorker
import androidx.work.Data
import androidx.work.WorkerParameters
import androidx.work.workDataOf
import com.unwrap.grep.core.AuthConfig
import com.unwrap.grep.core.SwiftBridge
import com.unwrap.grep.swiftbridge.ShareSaveCallback
import com.unwrap.grep.swiftbridge.ShareSaveHandle
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext
import org.swift.swiftkit.core.SwiftArena
import java.io.File
import kotlin.coroutines.resume

/**
 * 대기열 한 건을 올린다. Swift 런타임과 플랫폼 포트(HTTP·인증·파일)를 앱과 같은 설정·토큰 저장소로 설치하고,
 * Swift `ShareSaveHandle`에 저장을 맡긴다. Swift 핸들은 메인 스레드에서 부른다.
 */
class ShareSaveWorker(context: Context, params: WorkerParameters) : CoroutineWorker(context, params) {
    override suspend fun doWork(): Result {
        val input = inputData
        val kind = input.getString(ShareQueue.KEY_KIND) ?: return Result.failure()
        val value = input.getString(ShareQueue.KEY_VALUE) ?: return Result.failure()
        val fileBytes = if (kind == "file") readCachedFile(value) ?: return finish(ShareSaveResult.Failed(MISSING_FILE), value) else null
        val fileID = if (kind == "file") "share-$id" else value

        val json = withContext(Dispatchers.Main) {
            SwiftBridge.installPlatformPorts(
                applicationContext,
                input.getString(ShareQueue.KEY_API_BASE_URL).orEmpty(),
                AuthConfig(
                    supabaseUrl = input.getString(ShareQueue.KEY_SUPABASE_URL).orEmpty(),
                    supabaseAnonKey = input.getString(ShareQueue.KEY_SUPABASE_ANON_KEY).orEmpty(),
                ),
            )
            if (fileBytes != null && !SwiftBridge.registerFile(fileID, fileBytes)) return@withContext null
            try {
                save(kind, fileID, input)
            } finally {
                if (fileBytes != null) SwiftBridge.releaseFile(fileID)
            }
        }
        val result = json?.let(::decodeShareSaveResult) ?: ShareSaveResult.Retry("serverError")
        return finish(result, if (kind == "file") value else null)
    }

    private suspend fun save(kind: String, value: String, input: Data): String {
        val arena = SwiftArena.ofConfined()
        try {
            val handle = ShareSaveHandle.init(arena)
            return suspendCancellableCoroutine { continuation ->
                handle.save(
                    kind,
                    value,
                    input.getString(ShareQueue.KEY_FILE_NAME).orEmpty(),
                    input.getLong(ShareQueue.KEY_FILE_SIZE, 0L),
                    input.getString(ShareQueue.KEY_IDEMPOTENCY).orEmpty(),
                    object : ShareSaveCallback {
                        override fun complete(resultJson: String) {
                            if (continuation.isActive) continuation.resume(resultJson)
                        }
                    },
                )
            }
        } finally {
            arena.close()
        }
    }

    /** 결과를 대기열 걸음으로 바꾸고, 끝났으면(성공·실패) 캐시에 둔 파일을 지운다. */
    private fun finish(result: ShareSaveResult, cachedPath: String?): Result {
        val decision = shareWorkDecision(result, runAttemptCount)
        if (decision != ShareWorkDecision.RETRY) cachedPath?.let { File(it).delete() }
        val output = outputData(result)
        return when (decision) {
            ShareWorkDecision.SUCCESS -> Result.success(output)
            ShareWorkDecision.RETRY -> Result.retry()
            ShareWorkDecision.FAILURE -> Result.failure(output)
        }
    }

    private fun readCachedFile(path: String): ByteArray? = runCatching { File(path).readBytes() }.getOrNull()

    companion object {
        private const val MISSING_FILE = "missingFile"

        /** 받는 화면(#227)이 읽는 결과 값. */
        fun outputData(result: ShareSaveResult): Data = when (result) {
            is ShareSaveResult.Stored -> workDataOf(
                OUT_RESULT to result.kind.name,
                OUT_NUMBER to result.number,
                OUT_TITLE to result.title,
                OUT_ITEM_KIND to result.itemKind,
                OUT_STATUS to result.status,
            )
            ShareSaveResult.NotSignedIn -> workDataOf(OUT_RESULT to "NOT_SIGNED_IN")
            ShareSaveResult.SessionExpired -> workDataOf(OUT_RESULT to "SESSION_EXPIRED")
            is ShareSaveResult.Retry -> workDataOf(OUT_RESULT to "RETRY", OUT_REASON to result.reason)
            is ShareSaveResult.Failed -> workDataOf(OUT_RESULT to "FAILED", OUT_REASON to result.reason)
            ShareSaveResult.Cancelled -> workDataOf(OUT_RESULT to "CANCELLED")
        }

        const val OUT_RESULT = "result"
        const val OUT_NUMBER = "number"
        const val OUT_TITLE = "title"
        const val OUT_ITEM_KIND = "itemKind"
        const val OUT_STATUS = "status"
        const val OUT_REASON = "reason"
    }
}
