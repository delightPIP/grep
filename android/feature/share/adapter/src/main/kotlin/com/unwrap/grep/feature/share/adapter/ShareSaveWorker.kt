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
        // 다른 계정으로 바뀌었으면 버리고(MOB-003 규칙 7), 세션만 사라졌으면 보존한다(규칙 9).
        shareOwnerMismatch(owner = input.getString(ShareQueue.KEY_OWNER), current = ShareAccount.current(applicationContext))
            ?.let { return finish(it) }
        val fileBytes = if (kind == "file") {
            readStoredFile(value) ?: return finish(ShareSaveResult.Failed(ShareFailure(MISSING_FILE)))
        } else {
            null
        }
        val fileID = when {
            kind == "file" -> "share-$id"
            textInFile ->
                ShareQueue.textValue(input) ?: return finish(ShareSaveResult.Failed(ShareFailure(MISSING_FILE)))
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
        return finish(result)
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

    private fun finish(result: ShareSaveResult): Result {
        val decision = settleShareWork(
            result = result,
            attempt = runAttemptCount,
            input = inputData,
            hold = { ShareHeldStore.hold(applicationContext, id, it) },
            remember = { ShareFailureStore.record(applicationContext, it) },
        )
        return when (decision) {
            ShareWorkDecision.SUCCESS -> Result.success(outputData(result))
            ShareWorkDecision.RETRY -> Result.retry()
            ShareWorkDecision.HOLD, ShareWorkDecision.FAILURE -> Result.failure(outputData(result))
        }
    }

    private fun readStoredFile(path: String): ByteArray? = runCatching { File(path).readBytes() }.getOrNull()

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

/**
 * 결과를 대기열 걸음으로 바꾸고, 끝났으면(성공·실패) 받아 둔 파일을 지운다. 세션이 없으면 파일과 함께 보존한다(MOB-003 규칙 9).
 * 보존하지 못하면([hold]가 false) 다시 시도한다. 끝내 실패하면 다음에 앱을 열 때 알리도록 넣은 계정과 함께 남긴다(규칙 6·7).
 */
internal fun settleShareWork(
    result: ShareSaveResult,
    attempt: Int,
    input: Data,
    hold: (Data) -> Boolean,
    remember: (RememberedShareFailure) -> Unit,
): ShareWorkDecision {
    val decision = shareWorkDecision(result, attempt)
    when (decision) {
        ShareWorkDecision.RETRY -> Unit
        ShareWorkDecision.HOLD -> if (!hold(input)) return ShareWorkDecision.RETRY
        ShareWorkDecision.SUCCESS -> ShareQueue.storedFile(input)?.delete()
        ShareWorkDecision.FAILURE -> {
            ShareQueue.storedFile(input)?.delete()
            shareFailureToRemember(result)?.let { failure ->
                val label = input.getString(ShareQueue.KEY_LABEL).orEmpty()
                remember(RememberedShareFailure(label, failure, ownerSubject = input.getString(ShareQueue.KEY_OWNER)))
            }
        }
    }
    return decision
}
