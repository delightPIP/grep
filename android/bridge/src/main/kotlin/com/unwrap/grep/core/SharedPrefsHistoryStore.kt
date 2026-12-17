package com.unwrap.grep.core

import android.content.Context
import android.content.SharedPreferences
import com.unwrap.grep.generated.HistoryRecord
import com.unwrap.grep.generated.HistoryStoreError
import com.unwrap.grep.generated.HistoryStoreShell
import com.unwrap.grep.generated.ShellResult

/**
 * core `HistoryStore`의 셸 처리(COM-009, ADR-0024). 터미널 기록을 `SharedPreferences`에 저장하고 읽는다.
 */
class SharedPrefsHistoryStore(
    private val readValue: (String) -> String?,
    private val writeValues: (subject: String, payload: String) -> Unit,
    private val clearValues: () -> Unit,
) : HistoryStoreShell {
    constructor(context: Context) : this(context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE))

    constructor(prefs: SharedPreferences) : this(
        readValue = { key -> prefs.getString(key, null) },
        writeValues = { subject, payload ->
            prefs.edit().putString(KEY_SUBJECT, subject).putString(KEY_PAYLOAD, payload).apply()
        },
        clearValues = {
            prefs.edit().remove(KEY_SUBJECT).remove(KEY_PAYLOAD).apply()
        },
    )

    override fun load(reply: (ShellResult<HistoryRecord?, HistoryStoreError>) -> Unit) {
        val subject = readValue(KEY_SUBJECT)?.takeIf { it.isNotEmpty() }
        val payload = readValue(KEY_PAYLOAD)
        reply(ShellResult.Success(if (subject != null && payload != null) HistoryRecord(subject, payload) else null))
    }

    override fun save(record: HistoryRecord, reply: (ShellResult<Unit, HistoryStoreError>) -> Unit) {
        writeValues(record.subject, record.payload)
        reply(ShellResult.Success(Unit))
    }

    override fun clear(reply: (ShellResult<Unit, HistoryStoreError>) -> Unit) {
        clearValues()
        reply(ShellResult.Success(Unit))
    }

    companion object {
        /** 이 이름의 저장소는 백업·기기 간 전송에서 뺀다(앱 `res/xml`의 규칙 파일, `BackupRulesTest`). */
        const val PREFS_NAME = "grep_history_store"
        private const val KEY_SUBJECT = "subject"
        private const val KEY_PAYLOAD = "payload"
    }
}
