import AuthDomain
import FeatureLoggedOutInterface
import FeatureLoggedOutUI
import GrepCore
import Observation
import RIBs
import RIBsSwiftUI
import SwiftUI

/// 로그인 피처의 어댑터를 만든다(ADR-0015).
@MainActor
public final class LoggedOutScreenFactory: LoggedOutViewFactory {
    public init() {}

    public func makeLoggedOutView() -> any LoggedOutViewContract { LoggedOutScreen() }
}

/// 코어 `LoggedOutViewContract`를 구현하고 상태를 풀어 순수 뷰(`FeatureLoggedOutUI`)에 넘긴다.
@MainActor
final class LoggedOutScreen: StateViewContract, SwiftUIRenderable {
    var onAction: (@MainActor (LoggedOutViewAction) -> Void)?
    private let model = LoggedOutModel()

    func render(_ state: LoggedOutViewState) {
        model.state = state
    }

    func makeView() -> AnyView {
        AnyView(
            LoggedOutContent(model: model) { [weak self] action in
                self?.onAction?(action)
            }
        )
    }
}

@MainActor @Observable
final class LoggedOutModel {
    var state = LoggedOutViewState()
}

private struct LoggedOutContent: View {
    let model: LoggedOutModel
    let send: (LoggedOutViewAction) -> Void

    var body: some View {
        LoggedOutView(
            notice: model.state.notice.map(LoggedOutNoticeKind.init),
            isSigningIn: model.state.isSigningIn
        ) { choice in
            let provider: AuthProvider = switch choice {
            case .google: .google
            case .github: .github
            }
            send(.signInTapped(provider))
        }
    }

}

extension LoggedOutNoticeKind {
    /// 코어 알림을 순수 뷰가 그릴 값으로 푼다.
    init(_ notice: LoggedOutViewState.Notice) {
        switch notice {
        case .cancelled:
            self = .cancelled
        case .failed(let reason):
            self = .failed(reason: Self.failureReasonLabel(reason))
        case .expired:
            self = .expired
        case .signedOut:
            self = .signedOut
        case .signedOutEverywhere:
            self = .signedOutEverywhere
        }
    }

    private static func failureReasonLabel(_ reason: SignInFailureReason) -> String {
        switch reason {
        case .disconnected: "연결 끊김"
        case .timedOut: "응답 없음"
        case .denied: "권한 거부"
        }
    }
}
