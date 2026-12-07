import BundleDomain
import GrepDomain

/// `BundleRepository` 대역. 정해 둔 결과를 돌려주고 받은 호출을 남긴다.
@MainActor
public final class FakeBundleRepository: BundleRepository {
    public var listOutcome: BundleOutcome<[BundleEntry]> = .success([])
    public var pageOutcome: BundleOutcome<BundlePage> = .rejected(.bundleNotFound)
    public var deleteOutcome: BundleOutcome<Bool> = .success(true)
    public var addOutcome: BundleOutcome<BundleAdded> = .rejected(.bundleNotFound)
    public var removeOutcome: BundleOutcome<Int> = .rejected(.bundleNotFound)
    public private(set) var added: [(name: String, numbers: [Int])] = []
    public private(set) var removed: [(name: String, numbers: [Int])] = []
    public private(set) var deletedNames: [String] = []

    public init() {}

    public func list(accessToken: String) async -> BundleOutcome<[BundleEntry]> { listOutcome }

    public func page(name: String, limit: Int, cursor: String?, accessToken: String) async -> BundleOutcome<BundlePage> {
        pageOutcome
    }

    public func delete(name: String, accessToken: String) async -> BundleOutcome<Bool> {
        deletedNames.append(name)
        return deleteOutcome
    }

    public func add(name: String, numbers: [Int], accessToken: String) async -> BundleOutcome<BundleAdded> {
        added.append((name, numbers))
        return addOutcome
    }

    public func remove(name: String, numbers: [Int], accessToken: String) async -> BundleOutcome<Int> {
        removed.append((name, numbers))
        return removeOutcome
    }
}
