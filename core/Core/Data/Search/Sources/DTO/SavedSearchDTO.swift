import SearchDomain

/// 찾아둔 검색어 하나(api/openapi.yaml `SavedSearch`).
public struct SavedSearchDTO: Decodable, Equatable, Sendable {
    let query: String
    let count: Int

    func toDomain() -> SavedSearchEntry {
        SavedSearchEntry(query: query, count: count)
    }
}

/// 찾아둔 검색어 목록(api/openapi.yaml `listSavedSearches`).
public struct SavedSearchListDTO: Decodable, Equatable, Sendable {
    let searches: [SavedSearchDTO]

    func toDomain() -> [SavedSearchEntry] {
        searches.map { $0.toDomain() }
    }
}

/// 찾아두기 요청(api/openapi.yaml `saveSearch`).
public struct SavedSearchRequestDTO: Encodable, Equatable, Sendable {
    let query: String
}
