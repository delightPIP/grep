import CommonData

/// 자료 목록 한 쪽(api/openapi.yaml `listRecentItems`).
public struct ItemPageDTO: Decodable, Equatable, Sendable {
    let items: [ItemSummaryDTO]
    /// 기간 조건이 있을 때만 내려온다(#114).
    let total: Int?
    /// 없으면 마지막 쪽이다.
    let nextCursor: String?
}

/// 찾기 한 쪽(api/openapi.yaml `searchItems`).
public struct SearchPageDTO: Decodable, Equatable, Sendable {
    let items: [ItemSummaryDTO]
    let total: Int
    let nextCursor: String?
    /// 같은 검색어를 찾아뒀는지(#134). 서버가 주지 않을 수 있다.
    let isSavedSearch: Bool?
    /// 0건일 때만 오는 뜻이 가까운 자료(#128).
    let related: [ItemSummaryDTO]?
}

/// 번호로 다시 받은 자료(api/openapi.yaml `getItemStatuses`).
public struct ItemLookupDTO: Decodable, Equatable, Sendable {
    let items: [ItemSummaryDTO]
    /// 없거나 휴지통에 있는 번호.
    let missing: [Int]
}
