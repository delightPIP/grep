package com.unwrap.grep.feature.share.adapter

import android.content.Context
import androidx.work.CoroutineWorker
import androidx.work.Data
import androidx.work.WorkerParameters
import androidx.work.workDataOf
import com.unwrap.grep.core.AuthConfig
import com.unwrap.grep.core.ShareSaveRequest
import com.unwrap.grep.core.SwiftBridge
import com.unwrap.grep.feature.share.ui.ShareFailure
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext
import java.io.File
import kotlin.coroutines.resume

/**
 * 대기열 한 건을 올린다. Swift 런타임과 플랫폼 포트(HTTP·인증·파일)를 앱과 같은 설정·토큰 저장소로 설치하고,
 * 화면 없는 채널 세션(`SwiftBridge.saveShared`)으로 Swift `ShareSaver`에 저장을 맡긴다. 메인 스레드에서 부른다.
 */
class ShareSaveWorker(context: Context, params: WorkerParameters) : CoroutineWorker(context, params) {
    override suspend fun doWork(): Result {
        val input = inputData
        val kind = input.getString(ShareQueue.KEY_KIND) ?: return Result.failure()
        val value = input.getString(ShareQueue.KEY_VALUE) ?: return Result.failure()
        val textInFile = kind == "text" && input.getBoolean(ShareQueue.KEY_TEXT_IN_FILE, false)
        val cachedPath = if (kind == "file" || textInFile) value else null
        // MOB-003 규칙 7: 넣은 뒤 로그아웃했거나 다른 계정으로 바뀌었으면 지금 계정에 저장하지 않는다.
        val owner = input.getString(ShareQueue.KEY_OWNER)
        if (owner == null || ShareAccount.current(applicationContext) != owner) {
            return finish(ShareSaveResult.AccountChanged, cachedPath)
        }
        val fileBytes = if (kind == "file") {
            readCachedFile(value) ?: return finish(ShareSaveResult.Failed(ShareFailure(MISSING_FILE)), cachedPath)
        } else {
            null
        }
        val fileID = when {
            kind == "file" -> "share-$id"
            textInFile ->
                ShareQueue.textValue(input) ?: return finish(ShareSaveResult.Failed(ShareFailure(MISSING_FILE)), cachedPath)
            else -> value
        }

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
        val result = json?.let(::decodeShareSaveResult) ?: ShareSaveResult.Retry(ShareFailure(SERVER_ERROR))
        return finish(result, cachedPath)
    }

    /** 포트가 없으면 null(다시 시도한다). */
    private suspend fun save(kind: String, value: String, input: Data): String? {
        val request = ShareSaveRequest(
            kind = kind,
            value = value,
            fileName = input.getString(ShareQueue.KEY_FILE_NAME).orEmpty(),
            fileSize = input.getLong(ShareQueue.KEY_FILE_SIZE, 0L),
            idempotencyKey = input.getString(ShareQueue.KEY_IDEMPOTENCY).orEmpty(),
        )
        return suspendCancellableCoroutine { continuation ->
            val close = SwiftBridge.saveShared(request) { resultJson ->
                if (continuation.isActive) continuation.resume(resultJson)
            }
            if (close == null) {
                continuation.resume(null)
            } else {
                // 취소는 아무 스레드에서나 올 수 있다. 세션은 메인 스레드에서 닫는다.
                continuation.invokeOnCancellation { android.os.Handler(android.os.Looper.getMainLooper()).post(close) }
            }
        }
    }

    /**
     * 결과를 대기열 걸음으로 바꾸고, 끝났으면(성공·실패) 캐시에 둔 파일을 지운다.
     * 끝내 실패하면 다음에 앱을 열 때 알리도록 남긴다(MOB-003 규칙 6).
     */
    private fun finish(result: ShareSaveResult, cachedPath: String?): Result {
        val decision = shareWorkDecision(result, runAttemptCount)
        if (decision != ShareWorkDecision.RETRY) cachedPath?.let { File(it).delete() }
        if (decision == ShareWorkDecision.FAILURE) {
            shareFailureToRemember(result)?.let { failure ->
                val label = inputData.getString(ShareQueue.KEY_LABEL).orEmpty()
                ShareFailureStore.record(applicationContext, RememberedShareFailure(label, failure))
            }
        }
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
            ShareSaveResult.AccountChanged -> workDataOf(OUT_RESULT to "ACCOUNT_CHANGED")
            is ShareSaveResult.Retry -> failureData("RETRY", result.failure)
            is ShareSaveResult.Failed -> failureData("FAILED", result.failure)
            ShareSaveResult.Cancelled -> workDataOf(OUT_RESULT to "CANCELLED")
        }

        private fun failureData(result: String, failure: ShareFailure): Data = Data.Builder()
            .putString(OUT_RESULT, result)
            .putString(OUT_REASON, failure.reason)
            .apply {
                failure.fileName?.let { putString(OUT_FILE_NAME, it) }
                failure.bytes?.let { putLong(OUT_BYTES, it) }
                failure.fileExtension?.let { putString(OUT_FILE_EXTENSION, it) }
            }
            .build()

        const val OUT_RESULT = "result"
        const val OUT_FILE_NAME = "fileName"
        const val OUT_BYTES = "bytes"
        const val OUT_FILE_EXTENSION = "fileExtension"
        const val OUT_NUMBER = "number"
        const val OUT_TITLE = "title"
        const val OUT_ITEM_KIND = "itemKind"
        const val OUT_STATUS = "status"
        const val OUT_REASON = "reason"
    }
}
