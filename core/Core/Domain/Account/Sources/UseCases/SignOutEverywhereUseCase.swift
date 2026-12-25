import AuthDomain
import CommonDomain
import ConnectionDomain

/// 모든 기기에서 로그아웃한다(ACC-002 규칙 4). AI 도구 연결을 먼저 끊고, 끊지 못하면 세션을 끝내지 않는다.
@MainActor
public protocol SignOutEverywhereUseCase {
    func execute() async -> SignOutEverywhereOutcome
}

public enum SignOutEverywhereOutcome: Equatable, Sendable {
    case success
    /// 이 기기의 세션은 남아 있다.
    case failed(CommandFailure)
    case sessionExpired
    case cancelled
}

public struct SignOutEverywhereUseCaseImpl: SignOutEverywhereUseCase {
    private let connections: any ConnectionRepository
    private let session: any AuthSession

    public init(connections: any ConnectionRepository, session: any AuthSession) {
        self.connections = connections
        self.session = session
    }

    public func execute() async -> SignOutEverywhereOutcome {
        let revoked = await connections.revokeAll()
        guard !Task.isCancelled else { return .cancelled }
        switch revoked {
        case .success, .notFound: break
        case .failed(let reason): return .failed(reason)
        case .sessionExpired: return .sessionExpired
        case .cancelled: return .cancelled
        }
        return await session.signOutEverywhere() ? .success : .failed(.disconnected)
    }
}
