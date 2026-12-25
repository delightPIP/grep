import BundleDomain
import CommonTesting

// 묶음 UseCase 대역. 화면 테스트와 Example이 쓴다.

public final class FetchBundlesUseCaseStub: UseCaseStub<Void, BundleOutcome<[BundleEntry]>>, FetchBundlesUseCase {
    public init(outcome: BundleOutcome<[BundleEntry]>? = nil) {
        super.init(outcome: outcome, cancelled: .cancelled)
    }

    public func execute() async -> BundleOutcome<[BundleEntry]> {
        await answer(())
    }
}

/// `FetchBundlePageUseCase`가 받은 값.
public struct FetchBundlePageCall: Equatable, Sendable {
    public let name: String
    public let limit: Int
    public let cursor: String?

    public init(name: String, limit: Int, cursor: String?) {
        self.name = name
        self.limit = limit
        self.cursor = cursor
    }
}

public final class FetchBundlePageUseCaseStub: UseCaseStub<FetchBundlePageCall, BundleOutcome<BundlePage>>, FetchBundlePageUseCase {
    public init(outcome: BundleOutcome<BundlePage>? = nil) {
        super.init(outcome: outcome, cancelled: .cancelled)
    }

    public func execute(name: String, limit: Int, cursor: String?) async -> BundleOutcome<BundlePage> {
        await answer(FetchBundlePageCall(name: name, limit: limit, cursor: cursor))
    }
}

public final class DeleteBundleUseCaseStub: UseCaseStub<String, BundleOutcome<Bool>>, DeleteBundleUseCase {
    public init(outcome: BundleOutcome<Bool>? = nil) {
        super.init(outcome: outcome, cancelled: .cancelled)
    }

    public func execute(name: String) async -> BundleOutcome<Bool> {
        await answer(name)
    }
}

/// `AddItemsToBundleUseCase`가 받은 값.
public struct AddItemsToBundleCall: Equatable, Sendable {
    public let name: String
    public let numbers: [Int]

    public init(name: String, numbers: [Int]) {
        self.name = name
        self.numbers = numbers
    }
}

public final class AddItemsToBundleUseCaseStub: UseCaseStub<AddItemsToBundleCall, BundleOutcome<BundleAdded>>, AddItemsToBundleUseCase {
    public init(outcome: BundleOutcome<BundleAdded>? = nil) {
        super.init(outcome: outcome, cancelled: .cancelled)
    }

    public func execute(name: String, numbers: [Int]) async -> BundleOutcome<BundleAdded> {
        await answer(AddItemsToBundleCall(name: name, numbers: numbers))
    }
}

/// `RemoveItemsFromBundleUseCase`가 받은 값.
public struct RemoveItemsFromBundleCall: Equatable, Sendable {
    public let name: String
    public let numbers: [Int]

    public init(name: String, numbers: [Int]) {
        self.name = name
        self.numbers = numbers
    }
}

public final class RemoveItemsFromBundleUseCaseStub: UseCaseStub<RemoveItemsFromBundleCall, BundleOutcome<Int>>, RemoveItemsFromBundleUseCase {
    public init(outcome: BundleOutcome<Int>? = nil) {
        super.init(outcome: outcome, cancelled: .cancelled)
    }

    public func execute(name: String, numbers: [Int]) async -> BundleOutcome<Int> {
        await answer(RemoveItemsFromBundleCall(name: name, numbers: numbers))
    }
}
