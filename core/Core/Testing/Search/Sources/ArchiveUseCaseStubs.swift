import BundleDomain
import CommonDomain
import CommonTesting
import SearchDomain

// 보관함 UseCase 대역. 화면 테스트와 Example이 쓴다.

/// `FetchArchivePageUseCase`가 받은 값.
public struct FetchArchivePageCall: Equatable, Sendable {
    public let filter: ArchiveFilter
    public let period: String?
    public let cursor: String?

    public init(filter: ArchiveFilter, period: String?, cursor: String?) {
        self.filter = filter
        self.period = period
        self.cursor = cursor
    }
}

public final class FetchArchivePageUseCaseStub: UseCaseStub<FetchArchivePageCall, FetchOutcome<ArchivePage>>, FetchArchivePageUseCase {
    public init(outcome: FetchOutcome<ArchivePage>? = nil) {
        super.init(outcome: outcome, cancelled: .cancelled)
    }

    public func execute(filter: ArchiveFilter, period: String?, cursor: String?) async -> FetchOutcome<ArchivePage> {
        await answer(FetchArchivePageCall(filter: filter, period: period, cursor: cursor))
    }
}

public final class FetchAutoGroupsUseCaseStub: UseCaseStub<Void, FetchOutcome<[AutoGroupEntry]>>, FetchAutoGroupsUseCase {
    public init(outcome: FetchOutcome<[AutoGroupEntry]>? = nil) {
        super.init(outcome: outcome, cancelled: .cancelled)
    }

    public func execute() async -> FetchOutcome<[AutoGroupEntry]> {
        await answer(())
    }
}

public final class FetchArchiveBundlesUseCaseStub: UseCaseStub<Void, FetchOutcome<[BundleEntry]>>, FetchArchiveBundlesUseCase {
    public init(outcome: FetchOutcome<[BundleEntry]>? = nil) {
        super.init(outcome: outcome, cancelled: .cancelled)
    }

    public func execute() async -> FetchOutcome<[BundleEntry]> {
        await answer(())
    }
}

public final class FetchArchiveSavedSearchesUseCaseStub: UseCaseStub<Void, FetchOutcome<[SavedSearchEntry]>>, FetchArchiveSavedSearchesUseCase {
    public init(outcome: FetchOutcome<[SavedSearchEntry]>? = nil) {
        super.init(outcome: outcome, cancelled: .cancelled)
    }

    public func execute() async -> FetchOutcome<[SavedSearchEntry]> {
        await answer(())
    }
}
