import CommonDomain
import ItemDomain

/// 묶음(ARC-003). 목록·한 쪽·지우기·넣기·빼기.
@MainActor
public protocol BundleRepository: AnyObject {
    func list(accessToken: String) async -> BundleOutcome<[BundleEntry]>
    func page(name: String, limit: Int, cursor: String?, accessToken: String) async -> BundleOutcome<BundlePage>
    func delete(name: String, accessToken: String) async -> BundleOutcome<Bool>
    func add(name: String, numbers: [Int], accessToken: String) async -> BundleOutcome<BundleAdded>
    /// 뺀 뒤 남은 건수.
    func remove(name: String, numbers: [Int], accessToken: String) async -> BundleOutcome<Int>
}

public enum BundleOutcome<Value: Equatable>: Equatable {
    case success(Value)
    case rejected(BundleRejection)
    case sessionExpired
    case failed(CommandFailure)
    case cancelled
}

/// 서버가 거절한 이유.
public enum BundleRejection: Equatable, Sendable {
    /// 그 이름의 묶음이 없다.
    case bundleNotFound
    /// 없거나 휴지통에 있는 자료(ARC-001 규칙 10).
    case notFound(numbers: [Int])
    case invalidName(BundleNameProblem)
    case notInBundle(numbers: [Int])
}

/// 묶음 한 쪽.
public struct BundlePage: Equatable, Sendable {
    public let name: String
    public let total: Int
    public let items: [ItemSummary]
    public let nextCursor: String?

    public init(name: String, total: Int, items: [ItemSummary], nextCursor: String?) {
        self.name = name
        self.total = total
        self.items = items
        self.nextCursor = nextCursor
    }
}

/// 묶음에 넣은 결과.
public struct BundleAdded: Equatable, Sendable {
    public let name: String
    public let count: Int
    /// 이미 들어 있던 건수.
    public let alreadyCount: Int

    public init(name: String, count: Int, alreadyCount: Int) {
        self.name = name
        self.count = count
        self.alreadyCount = alreadyCount
    }
}
