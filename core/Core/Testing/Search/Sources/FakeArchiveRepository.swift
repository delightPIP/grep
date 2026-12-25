import BundleDomain
import CommonDomain
import SearchDomain

/// 정한 결과를 돌려주고 받은 요청을 모으는 `ArchiveRepository`.
@MainActor
public final class FakeArchiveRepository: ArchiveRepository {
    public var pageOutcome: FetchOutcome<ArchivePage> = .success(ArchivePage(items: [], nextCursor: nil))
    public var groupsOutcome: FetchOutcome<[AutoGroupEntry]> = .success([])
    public var bundlesOutcome: FetchOutcome<[BundleEntry]> = .success([])
    public var savedSearchesOutcome: FetchOutcome<[SavedSearchEntry]> = .success([])
    /// 받은 `page` 요청(거르기, 날짜, 커서), 차례대로.
    public private(set) var pageRequests: [(filter: ArchiveFilter, period: String?, cursor: String?)] = []
    public private(set) var sideRequestCount = 0

    public init() {}

    public func page(filter: ArchiveFilter, period: String?, cursor: String?) async -> FetchOutcome<ArchivePage> {
        pageRequests.append((filter, period, cursor))
        return pageOutcome
    }

    public func autoGroups() async -> FetchOutcome<[AutoGroupEntry]> {
        sideRequestCount += 1
        return groupsOutcome
    }

    public func bundles() async -> FetchOutcome<[BundleEntry]> { bundlesOutcome }

    public func savedSearches() async -> FetchOutcome<[SavedSearchEntry]> { savedSearchesOutcome }
}
