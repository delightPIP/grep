package com.unwrap.grep.core

import com.unwrap.grep.generated.ShareFailureInboxError
import com.unwrap.grep.generated.ShareFailureInboxShell
import com.unwrap.grep.generated.ShareFailureNotice
import com.unwrap.grep.generated.ShellResult
import org.json.JSONArray

/**
 * core `ShareFailureInbox`의 셸 처리(MOB-003 규칙 6). [takeJson]은 공유 실패 저장소에서 꺼낸
 * `[{"name":…,"reason":{"kind":…}}]`를 돌려주고, 꺼낸 것은 다시 내지 않는다. 읽지 못하면 `unavailable`.
 */
class JsonShareFailureInbox(
    private val takeJson: () -> String,
) : ShareFailureInboxShell {
    override fun take(reply: (ShellResult<List<ShareFailureNotice>, ShareFailureInboxError>) -> Unit) {
        val notices = runCatching {
            val array = JSONArray(takeJson())
            List(array.length()) { ShareFailureNotice.fromJson(array.getJSONObject(it)) }
        }
        reply(notices.fold({ ShellResult.Success(it) }, { ShellResult.Failure(ShareFailureInboxError.Unavailable) }))
    }
}
