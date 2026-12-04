package com.unwrap.grep.core

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import com.unwrap.grep.generated.ClipboardError
import com.unwrap.grep.generated.ClipboardPortShell
import com.unwrap.grep.generated.ShellResult

/**
 * core `ClipboardPort`의 셸 처리(ADR-0024). 시스템 클립보드에 글을 넣고, 넣지 못하면 `denied`로 답한다(COM-008).
 */
class AndroidClipboardPort(
    private val copyText: (String) -> Boolean,
) : ClipboardPortShell {
    constructor(context: Context) : this(
        copyText = { text ->
            try {
                val manager = context.getSystemService(Context.CLIPBOARD_SERVICE) as? ClipboardManager
                if (manager == null) {
                    false
                } else {
                    manager.setPrimaryClip(ClipData.newPlainText("grep", text))
                    true
                }
            } catch (_: Throwable) {
                false
            }
        },
    )

    override fun copy(text: String, reply: (ShellResult<Unit, ClipboardError>) -> Unit) {
        reply(if (copyText(text)) ShellResult.Success(Unit) else ShellResult.Failure(ClipboardError.Denied))
    }
}
