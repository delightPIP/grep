import CommonDomain
import ItemDomain

/// 자료 목록 조회(COM-008, ARC-002, ARC-005). 최근 저장 순·찾기·번호로 다시 받기.
@MainActor
public protocol SearchRepository: AnyObject {
    /// 최근 저장 순 한 쪽. `cursor`는 앞 응답의 `nextCursor`다.
    func recent(limit: Int, cursor: String?, period: Period?) async -> ItemPageOutcome
    /// 찾기 한 쪽.
    func search(
        _ query: SearchQuery, limit: Int, cursor: String?, period: Period?
    ) async -> SearchPageOutcome
    /// 번호로 자료를 다시 받는다(ARC-005 규칙 10).
    func statuses(of numbers: [Int]) async -> ItemLookupOutcome
}

public enum ItemPageOutcome: Equatable, Sendable {
    /// `nextCursor`가 nil이면 마지막 쪽이다. `total`은 기간 조건이 있을 때만 있다(#114).
    case page(items: [ItemSummary], total: Int?, nextCursor: String?)
    case sessionExpired
    case failed(CommandFailure)
    case cancelled
}

public enum SearchPageOutcome: Equatable, Sendable {
    /// `isSavedSearch`는 같은 검색어를 찾아뒀는지(#134). 모르면 nil.
    /// `related`는 0건일 때만 오는 뜻이 가까운 자료(최대 3건, #128).
    case page(items: [ItemSummary], total: Int, nextCursor: String?, isSavedSearch: Bool?, related: [ItemSummary])
    case sessionExpired
    case failed(CommandFailure)
    case cancelled
}

public enum ItemLookupOutcome: Equatable, Sendable {
    /// `missing`은 없거나 휴지통에 있는 번호다.
    case found(items: [ItemSummary], missing: [Int])
    case sessionExpired
    /// 세션 만료가 아닌 401. 같은 요청을 다시 보내도 같은 답이다.
    case unauthorized
    case failed(CommandFailure)
    case cancelled
}
