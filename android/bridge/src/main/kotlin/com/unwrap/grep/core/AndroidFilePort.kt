package com.unwrap.grep.core

import com.unwrap.grep.generated.FilePortShell
import com.unwrap.grep.generated.FileUploadError
import com.unwrap.grep.generated.ShellResult
import java.net.HttpURLConnection
import java.net.SocketTimeoutException
import java.net.URL
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

/**
 * core `FilePort`의 셸 처리(ADR-0024). 공유로 받은 파일 바이트를 메모리에 들고 있다가
 * 서명 URL로 HTTP PUT 업로드를 하고, 놓으라고 하면 바이트를 놓는다.
 * 업로드는 백그라운드에서 하고 `reply`도 그 스레드에서 부른다. 생성 스토어가 메인 스레드로 넘긴다.
 * Swift가 호출을 취소해도 업로드는 끝까지 간다. 늦은 응답은 Swift 채널이 버린다(라이브러리 결정 0043).
 */
class AndroidFilePort(
    private val executor: ExecutorService = Executors.newCachedThreadPool(),
) : FilePortShell {
    private val files = ConcurrentHashMap<String, ByteArray>()

    /** 업로드 대상 파일 바이트를 등록한다. */
    fun register(fileID: String, bytes: ByteArray) {
        files[fileID] = bytes
    }

    /** 등록한 바이트를 놓는다. */
    fun release(fileID: String) {
        files.remove(fileID)
    }

    override fun upload(fileID: String, uploadURL: String, reply: (ShellResult<Unit, FileUploadError>) -> Unit) {
        val bytes = files[fileID] ?: return reply(ShellResult.Failure(FileUploadError.MissingFile))
        executor.submit {
            val result = runCatching { uploadBytes(uploadURL, bytes) }.fold(
                onSuccess = { status ->
                    if (status in 200..299) ShellResult.Success(Unit) else ShellResult.Failure(FileUploadError.Rejected)
                },
                onFailure = { error ->
                    ShellResult.Failure(if (error is SocketTimeoutException) FileUploadError.TimedOut else FileUploadError.Unreachable)
                },
            )
            reply(result)
        }
    }

    override fun release(fileID: String, reply: (ShellResult<Unit, FileUploadError>) -> Unit) {
        release(fileID)
        reply(ShellResult.Success(Unit))
    }

    /** 아직 읽기를 구현하지 않았다. core 기본 동작과 같게 가져오기를 `missingFile`로 알린다. */
    override fun readText(fileID: String, reply: (ShellResult<String, FileUploadError>) -> Unit) {
        reply(ShellResult.Failure(FileUploadError.MissingFile))
    }

    fun shutdown() {
        files.clear()
        executor.shutdownNow()
    }

    private fun uploadBytes(uploadURL: String, bytes: ByteArray): Int {
        val connection = URL(uploadURL).openConnection() as HttpURLConnection
        try {
            connection.requestMethod = "PUT"
            connection.connectTimeout = TIMEOUT_MILLIS
            connection.readTimeout = TIMEOUT_MILLIS
            connection.doOutput = true
            connection.setFixedLengthStreamingMode(bytes.size)
            connection.setRequestProperty("Content-Type", "application/octet-stream")
            connection.outputStream.use { it.write(bytes) }
            return connection.responseCode
        } finally {
            connection.disconnect()
        }
    }

    private companion object {
        const val TIMEOUT_MILLIS = 30_000
    }
}
