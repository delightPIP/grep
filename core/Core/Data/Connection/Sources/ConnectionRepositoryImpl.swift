import ConnectionDomain
import GrepCore
import GrepData

/// `ConnectionRepository`를 서버 API로 채운다.
@MainActor
public final class ConnectionRepositoryImpl: ConnectionRepository {
    private let httpTransport: any HTTPTransport

    public init(httpTransport: any HTTPTransport) {
        self.httpTransport = httpTransport
    }

    public func takeNotices(accessToken: String) async -> [ConnectionNotice] {
        await ConnectionNoticesAPI.take(transport: httpTransport, accessToken: accessToken)
    }

    public func revokeAll(accessToken: String) async {
        await ConnectionNoticesAPI.revokeAll(transport: httpTransport, accessToken: accessToken)
    }
}
