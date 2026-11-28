package com.unwrap.grep.feature.share.adapter

import androidx.work.Data
import androidx.work.WorkInfo
import com.unwrap.grep.feature.share.ui.ShareRowState

/** 대기열 작업 상태를 시트 한 줄로. `waitingForNetwork`는 망이 없어 작업이 아직 돌지 않는 때. */
fun shareRowState(item: ShareItem, info: WorkInfo?, waitingForNetwork: Boolean): ShareRowState {
    val label = shareItemLabel(item)
    if (info == null) return ShareRowState.Saving(label)
    return when (info.state) {
        WorkInfo.State.SUCCEEDED, WorkInfo.State.FAILED -> finishedRow(label, item, info.outputData)
        WorkInfo.State.CANCELLED -> ShareRowState.Failed(label, "cancelled")
        WorkInfo.State.ENQUEUED, WorkInfo.State.BLOCKED ->
            if (waitingForNetwork || info.runAttemptCount > 0) ShareRowState.Waiting(label) else ShareRowState.Saving(label)
        WorkInfo.State.RUNNING -> ShareRowState.Saving(label)
    }
}

/** 작업자가 남긴 결과 값(`ShareSaveWorker.outputData`)을 줄로. */
fun finishedRow(label: String, item: ShareItem, output: Data): ShareRowState {
    val number = output.getInt(ShareSaveWorker.OUT_NUMBER, 0)
    val reason = output.getString(ShareSaveWorker.OUT_REASON) ?: "serverError"
    return when (output.getString(ShareSaveWorker.OUT_RESULT)) {
        "SAVED" -> ShareRowState.Saved(
            label = label,
            title = output.getString(ShareSaveWorker.OUT_TITLE).orEmpty().ifEmpty { label },
            bodyArrived = shareItemCarriesBody(item),
        )
        "DUPLICATE" -> ShareRowState.Duplicate(label, number)
        "IN_TRASH" -> ShareRowState.InTrash(label, number)
        "NOT_SIGNED_IN", "SESSION_EXPIRED" -> ShareRowState.NotSignedIn(label)
        else -> ShareRowState.Failed(label, reason)
    }
}
