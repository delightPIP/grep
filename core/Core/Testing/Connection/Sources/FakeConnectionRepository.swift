import ConnectionDomain
import GrepDomain

/// `ConnectionRepository` 대역. 정해 둔 결과를 돌려주고 받은 호출을 남긴다.
@MainActor
public final class FakeConnectionRepository: ConnectionRepository {
    public var listOutcome: ConnectionOutcome<ConnectionList>
    public var endOutcome: ConnectionOutcome<EndedConnection>
    public var notices: [ConnectionNotice]
    public var revokeAllOutcome: ConnectionOutcome<Int> = .success(0)
    public private(set) var endedNumbers: [Int] = []
    public private(set) var revokeAllCount = 0

    public init(
        listOutcome: ConnectionOutcome<ConnectionList> = .success(ConnectionList(mcpUrl: "https://grep.example/mcp", connections: [])),
        endOutcome: ConnectionOutcome<EndedConnection> = .notFound,
        notices: [ConnectionNotice] = []
    ) {
        self.listOutcome = listOutcome
        self.endOutcome = endOutcome
        self.notices = notices
    }

    public func list(accessToken: String) async -> ConnectionOutcome<ConnectionList> { listOutcome }

    public func end(number: Int, accessToken: String) async -> ConnectionOutcome<EndedConnection> {
        endedNumbers.append(number)
        return endOutcome
    }

    public func takeNotices(accessToken: String) async -> [ConnectionNotice] { notices }

    public func revokeAll(accessToken: String) async -> ConnectionOutcome<Int> {
        revokeAllCount += 1
        return revokeAllOutcome
    }
}
