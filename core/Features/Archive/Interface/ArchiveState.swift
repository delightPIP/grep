import BundleDomain
import ItemDomain
@_exported import SearchDomain

/// 보관함 탭의 상태(#168, ARC-007). 필드 이름의 원본은 `web/support/view-state.ts`의 `ArchiveState`.
public struct ArchiveState: Equatable, Sendable {
    /// 자동 묶음(ARC-007). 0건은 서버가 뺀다.
    public let groups: [AutoGroupEntry]
    /// 묶음. 0건도 보인다(ARC-003 규칙 18).
    public let bundles: [BundleEntry]
    /// 찾아둔 검색. 0건은 숨긴다(ARC-012).
    public let savedSearches: [SavedSearchEntry]
    public let filter: ArchiveFilter
    /// [filter]와 함께 거는 날짜(터미널 시점 F22 낱말, #278). nil이면 날짜로 거르지 않는다.
    public let period: String?
    public let items: [ItemSummary]
    public let hasMore: Bool
    /// 지금 조건에 맞는 전체 건수(U5-B-09). 받기 전이면 nil.
    public let total: Int?
    /// 보관함에서 고르기 확인이 실패했을 때 다시 시도할 명령(U16-A-11, MOB-002 규칙 9). 없으면 nil.
    public let pickError: String?
    public let status: ArchiveStatus

    public init(
        groups: [AutoGroupEntry] = [],
        bundles: [BundleEntry] = [],
        savedSearches: [SavedSearchEntry] = [],
        filter: ArchiveFilter = .all,
        period: String? = nil,
        items: [ItemSummary] = [],
        hasMore: Bool = false,
        total: Int? = nil,
        pickError: String? = nil,
        status: ArchiveStatus = .idle
    ) {
        self.groups = groups
        self.bundles = bundles
        self.savedSearches = savedSearches
        self.filter = filter
        self.period = period
        self.items = items
        self.hasMore = hasMore
        self.total = total
        self.pickError = pickError
        self.status = status
    }
}

public enum ArchiveStatus: String, Equatable, Sendable {
    case idle
    case loading
    case error
}
