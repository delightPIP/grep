package com.unwrap.grep.feature.loggedout.adapter

import androidx.compose.runtime.Composable
import com.unwrap.grep.feature.loggedout.ui.LoggedOutNoticeUi
import com.unwrap.grep.feature.loggedout.ui.LoggedOutView
import com.unwrap.grep.feature.loggedout.ui.SignInFailureReasonUi
import com.unwrap.grep.generated.AuthProvider
import com.unwrap.grep.generated.LoggedOutChannelScreen
import com.unwrap.grep.generated.LoggedOutViewAction
import com.unwrap.grep.generated.LoggedOutViewStateNotice

/** 단독 실행 앱이 고르는 Swift `DemoFeature` 원시값. */
const val LOGGED_OUT_KIND = "loggedOut"

/** 채널 안내 값의 `kind`·`reason` 문자열을 순수 뷰 안내 값으로 바꾼다. */
internal fun decodeLoggedOutNotice(noticeKind: String?, failureReason: String?): LoggedOutNoticeUi? = when (noticeKind) {
    "cancelled" -> LoggedOutNoticeUi.Cancelled
    "failed" -> {
        val reason = when (failureReason) {
            "disconnected" -> SignInFailureReasonUi.DISCONNECTED
            "timedOut" -> SignInFailureReasonUi.TIMED_OUT
            else -> SignInFailureReasonUi.DENIED
        }
        LoggedOutNoticeUi.Failed(reason)
    }
    "expired" -> LoggedOutNoticeUi.Expired
    // shortcut: 모든 기기 로그아웃(#93 계약)은 Android 화면 이슈(#113)에서 따로 그린다. 그때까지 로그아웃됨으로 보인다
    "signedOut", "signedOutEverywhere" -> LoggedOutNoticeUi.SignedOut
    else -> null
}

internal fun decodeLoggedOutNotice(notice: LoggedOutViewStateNotice?): LoggedOutNoticeUi? {
    val json = notice?.toJson() ?: return null
    return decodeLoggedOutNotice(json.optString("kind"), json.optString("reason"))
}

/** 채널 화면의 상태와 액션을 순수 뷰(`:feature:loggedout:ui`)에 넘긴다. 첫 상태가 오기 전에는 빈 화면 값으로 그린다. */
@Composable
fun LoggedOutScreen(screen: LoggedOutChannelScreen) {
    val state = screen.state
    LoggedOutView(
        notice = decodeLoggedOutNotice(state?.notice),
        isSigningIn = state?.isSigningIn ?: false,
        onSignIn = { provider -> screen.dispatch(LoggedOutViewAction.SignInTapped(AuthProvider.fromJsonValue(provider.rawValue))) },
    )
}
