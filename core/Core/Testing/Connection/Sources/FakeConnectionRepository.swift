import ConnectionDomain

/// `ConnectionRepository` 대역. 정해 둔 결과를 돌려주고 받은 호출을 남긴다.
@MainActor
public final class FakeConnectionRepository: ConnectionRepository {
    public var listOutcome: ConnectionOutcome<ConnectionList>
    public var endOutcome: ConnectionOutcome<EndedConnection>
    public var notices: [ConnectionNotice]
    public var revokeAllOutcome: ConnectionOutcome<Int> = .success(0)
    public private(set) var endedNumbers: [Int] = []
    public private(set) var revokeAllCount = 0
    /// `revokeAll()`마다 답하기 전에 부른다. 끊는 사이에 끼어드는 일을 만든다.
    public var onRevokeAll: (() -> Void)?

    public init(
        listOutcome: ConnectionOutcome<ConnectionList> = .success(ConnectionList(mcpUrl: "https://grep.example/mcp", connections: [])),
        endOutcome: ConnectionOutcome<EndedConnection> = .notFound,
        notices: [ConnectionNotice] = []
    ) {
        self.listOutcome = listOutcome
        self.endOutcome = endOutcome
        self.notices = notices
    }

    public func list() async -> ConnectionOutcome<ConnectionList> { listOutcome }

    public func end(number: Int) async -> ConnectionOutcome<EndedConnection> {
        endedNumbers.append(number)
        return endOutcome
    }

    public func takeNotices() async -> [ConnectionNotice] { notices }

    public func revokeAll() async -> ConnectionOutcome<Int> {
        revokeAllCount += 1
        onRevokeAll?()
        return revokeAllOutcome
    }
}
