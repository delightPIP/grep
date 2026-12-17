@testable import FeatureLoggedOutAdapter
import FeatureLoggedOutInterface
@testable import FeatureLoggedOutUI
import GrepCore
import Testing

/// 로그인 화면 맨 위 알림 줄(ACC-001·ACC-002 사용자 문구).
struct LoggedOutNoticeTests {
    @Test func 모든기기에서로그아웃했을때_알림을풀면_이기기로그아웃과다른알림으로두는지() {
        // given
        let notice = LoggedOutViewState.Notice.signedOutEverywhere

        // when
        let kind = LoggedOutNoticeKind(notice)

        // then
        #expect(kind == .signedOutEverywhere)
    }

    @Test func 이기기에서로그아웃했을때_알림을풀면_로그아웃알림으로두는지() {
        // given
        let notice = LoggedOutViewState.Notice.signedOut

        // when
        let kind = LoggedOutNoticeKind(notice)

        // then
        #expect(kind == .signedOut)
    }

    @Test(arguments: [
        (LoggedOutNoticeKind.signedOutEverywhere, "모든 기기 로그아웃됨"),
        (.signedOut, "로그아웃됨"),
        (.cancelled, "로그인 취소됨"),
        (.failed(reason: "연결 끊김"), "로그인 실패:"),
        (.expired, "로그인 만료"),
    ])
    func 알림이있을때_굵은글을물으면_정책문구를돌려주는지(kind: LoggedOutNoticeKind, headline: String) {
        // given
        // when
        let shown = kind.headline

        // then
        #expect(shown == headline)
    }
}
