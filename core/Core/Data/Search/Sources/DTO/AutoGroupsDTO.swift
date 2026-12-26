import SearchDomain

/// 자동 묶음(api/openapi.yaml `listAutoGroups`).
public struct AutoGroupsDTO: Decodable, Equatable, Sendable {
    struct Count: Decodable, Equatable, Sendable {
        let key: String
        let count: Int
    }

    /// 서버 날짜 키 → 계약 값.
    private static let periodValues = ["today": "today", "thisWeek": "week", "thisMonth": "month", "earlier": "earlier"]

    let kinds: [Count]
    let sources: [Count]
    let periods: [Count]
    let tags: [Count]

    /// 0건은 뺀다(ARC-007). 모르는 날짜 키도 뺀다.
    func toDomain() -> [AutoGroupEntry] {
        let entries = kinds.map { AutoGroupEntry(group: .format, value: $0.key, count: $0.count) }
            + sources.map { AutoGroupEntry(group: .source, value: $0.key, count: $0.count) }
            + periods.compactMap { period in
                Self.periodValues[period.key].map { AutoGroupEntry(group: .date, value: $0, count: period.count) }
            }
            + tags.map { AutoGroupEntry(group: .tag, value: $0.key, count: $0.count) }
        return entries.filter { $0.count > 0 }
    }
}
