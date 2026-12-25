/// 서버에 다시 묻기 전까지 기다린다.
@MainActor
public protocol WaitForPollUseCase {
    /// 주기가 지나거나 작업이 취소되면 돌아온다. 취소됐는지는 부른 쪽이 확인한다.
    func execute(_ poll: TerminalPoll) async
}

/// 터미널이 되풀이해 묻는 것과 그 주기.
public enum TerminalPoll: Equatable, Sendable, CaseIterable {
    /// 처리 중 자료의 상태(ARC-005 규칙 10).
    case itemStatus
    /// 북마크 가져오기의 진행(#127).
    case importProgress
    /// 끊긴 서버에 다시 닿는지(COM-010).
    case reconnect

    public var interval: Duration {
        switch self {
        case .itemStatus, .importProgress: .seconds(2)
        case .reconnect: .seconds(5)
        }
    }
}

public struct WaitForPollUseCaseImpl: WaitForPollUseCase {
    private let timer: any PollTimer

    public init(timer: any PollTimer) {
        self.timer = timer
    }

    public func execute(_ poll: TerminalPoll) async {
        await timer.wait(for: poll.interval)
    }
}
