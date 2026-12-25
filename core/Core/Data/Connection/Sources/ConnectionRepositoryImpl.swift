import ConnectionDomain
import GrepData
import NetworkInfrastructure

/// `ConnectionRepository`를 서버 API로 채운다.
@MainActor
public final class ConnectionRepositoryImpl: ConnectionRepository {
    private let httpTransport: any HTTPTransport
    private let tokenProvider: any AccessTokenProvider

    public init(httpTransport: any HTTPTransport, tokenProvider: any AccessTokenProvider) {
        self.httpTransport = httpTransport
        self.tokenProvider = tokenProvider
    }

    public func list() async -> ConnectionOutcome<ConnectionList> {
        await tokenProvider.withToken(expired: .sessionExpired, cancelled: .cancelled) { token in
            await ConnectionsAPI.list(transport: httpTransport, accessToken: token).outcome {
                ConnectionList(mcpUrl: $0.mcpUrl, connections: $0.connections)
            }
        }
    }

    public func end(number: Int) async -> ConnectionOutcome<EndedConnection> {
        await tokenProvider.withToken(expired: .sessionExpired, cancelled: .cancelled) { token in
            await ConnectionsAPI.end(number: number, transport: httpTransport, accessToken: token).outcome {
                EndedConnection(client: $0.client, already: $0.already)
            }
        }
    }

    public func takeNotices() async -> [ConnectionNotice] {
        await tokenProvider.withToken(expired: [], cancelled: []) { token in
            await ConnectionNoticesAPI.take(transport: httpTransport, accessToken: token)
        }
    }

    /// 모든 기기 로그아웃의 첫 단계다. 로그인 모듈을 부르지 못한 것은 세션 만료가 아니라 실패로 알려 다시 누를 수 있게 한다.
    public func revokeAll() async -> ConnectionOutcome<Int> {
        let token: String?
        do {
            token = try await tokenProvider.accessToken()
        } catch {
            return .failed(.disconnected)
        }
        guard let token else { return .sessionExpired }
        return await ConnectionsAPI.revokeAll(transport: httpTransport, accessToken: token).outcome { $0 }
    }
}

private extension ConnectionsAPI.Outcome {
    func outcome<Other: Equatable>(_ transform: (Value) -> Other) -> ConnectionOutcome<Other> {
        switch self {
        case .success(let value): .success(transform(value))
        case .notFound: .notFound
        case .sessionExpired: .sessionExpired
        case .failed(let reason): .failed(reason)
        case .cancelled: .cancelled
        }
    }
}
