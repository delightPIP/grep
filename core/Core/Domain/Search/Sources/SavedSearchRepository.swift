import CommonDomain

/// 찾아두기(ARC-002 `찾아두기`, #134).
@MainActor
public protocol SavedSearchRepository: AnyObject {
    func list() async -> SavedSearchOutcome<[SavedSearchEntry]>
    func save(query: String) async -> SavedSearchOutcome<SavedSearch>
    func delete(query: String) async -> SavedSearchOutcome<Bool>
}

public enum SavedSearchOutcome<Value: Equatable>: Equatable {
    case success(Value)
    /// 지울 찾아둔 검색어가 없다.
    case notFound
    /// 검색어가 규칙(1~40자)에 맞지 않는다.
    case rejected
    case sessionExpired
    case failed(CommandFailure)
    case cancelled
}

extension SavedSearchOutcome: Sendable where Value: Sendable {}

/// 찾아둔 결과.
public struct SavedSearch: Equatable, Sendable {
    public let query: String
    public let count: Int
    /// 이미 찾아둔 검색어였다.
    public let already: Bool

    public init(query: String, count: Int, already: Bool) {
        self.query = query
        self.count = count
        self.already = already
    }
}
