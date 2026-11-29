package com.unwrap.grep.feature.share.adapter

import androidx.work.Data
import androidx.work.WorkInfo
import com.unwrap.grep.feature.share.ui.ShareFailure
import com.unwrap.grep.feature.share.ui.ShareRowState
import com.unwrap.grep.feature.share.ui.shareKindWord

/** 대기열 작업 상태를 시트 한 줄로. `waitingForNetwork`는 망이 없어 작업이 아직 돌지 않는 때. */
fun shareRowState(item: ShareItem, info: WorkInfo?, waitingForNetwork: Boolean): ShareRowState {
    val label = shareItemLabel(item)
    if (info == null) return ShareRowState.Saving(label)
    return when (info.state) {
        WorkInfo.State.SUCCEEDED, WorkInfo.State.FAILED -> finishedRow(label, item, info.outputData)
        WorkInfo.State.CANCELLED -> ShareRowState.Failed(label, ShareFailure(SERVER_ERROR))
        WorkInfo.State.ENQUEUED, WorkInfo.State.BLOCKED ->
            if (waitingForNetwork || info.runAttemptCount > 0) ShareRowState.Waiting(label) else ShareRowState.Saving(label)
        WorkInfo.State.RUNNING -> ShareRowState.Saving(label)
    }
}

/** 작업자가 남긴 결과 값(`ShareSaveWorker.outputData`)을 줄로. */
fun finishedRow(label: String, item: ShareItem, output: Data): ShareRowState {
    val number = output.getInt(ShareSaveWorker.OUT_NUMBER, 0)
    val failure = ShareFailure(
        reason = output.getString(ShareSaveWorker.OUT_REASON) ?: SERVER_ERROR,
        fileName = output.getString(ShareSaveWorker.OUT_FILE_NAME),
        bytes = output.getLong(ShareSaveWorker.OUT_BYTES, -1L).takeIf { it >= 0 },
        fileExtension = output.getString(ShareSaveWorker.OUT_FILE_EXTENSION),
    )
    return when (output.getString(ShareSaveWorker.OUT_RESULT)) {
        "SAVED" -> ShareRowState.Saved(
            label = label,
            number = number,
            kindWord = shareKindWord(output.getString(ShareSaveWorker.OUT_ITEM_KIND).orEmpty(), label),
            bodyArrived = shareItemCarriesBody(item),
        )
        "DUPLICATE" -> ShareRowState.Duplicate(label, number)
        "IN_TRASH" -> ShareRowState.InTrash(label, number)
        "NOT_SIGNED_IN", "SESSION_EXPIRED", "ACCOUNT_CHANGED" -> ShareRowState.NotSignedIn(label)
        else -> ShareRowState.Failed(label, failure)
    }
}
