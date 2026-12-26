import BundleDomain

/// `BundleRepository` 대역. 정해 둔 결과를 돌려주고 받은 호출을 남긴다.
@MainActor
public final class FakeBundleRepository: BundleRepository {
    public struct PageRequest: Equatable {
        public let name: String
        public let limit: Int
        public let cursor: String?

        public init(name: String, limit: Int, cursor: String?) {
            self.name = name
            self.limit = limit
            self.cursor = cursor
        }
    }

    public var listOutcome: BundleOutcome<[BundleEntry]> = .success([])
    public var pageOutcome: BundleOutcome<BundlePage> = .rejected(.bundleNotFound)
    public var deleteOutcome: BundleOutcome<Bool> = .success(true)
    public var addOutcome: BundleOutcome<BundleAdded> = .rejected(.bundleNotFound)
    public var removeOutcome: BundleOutcome<Int> = .rejected(.bundleNotFound)
    public private(set) var added: [(name: String, numbers: [Int])] = []
    public private(set) var removed: [(name: String, numbers: [Int])] = []
    public private(set) var deletedNames: [String] = []
    public private(set) var pageRequests: [PageRequest] = []

    public init() {}

    public func list() async -> BundleOutcome<[BundleEntry]> { listOutcome }

    public func page(name: String, limit: Int, cursor: String?) async -> BundleOutcome<BundlePage> {
        pageRequests.append(PageRequest(name: name, limit: limit, cursor: cursor))
        return pageOutcome
    }

    public func delete(name: String) async -> BundleOutcome<Bool> {
        deletedNames.append(name)
        return deleteOutcome
    }

    public func add(name: String, numbers: [Int]) async -> BundleOutcome<BundleAdded> {
        added.append((name, numbers))
        return addOutcome
    }

    public func remove(name: String, numbers: [Int]) async -> BundleOutcome<Int> {
        removed.append((name, numbers))
        return removeOutcome
    }
}
