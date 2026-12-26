import SearchDomain

/// `최근 [개수] [시점]`(commands 3절, #114). 한 쪽에 받을 건수와 시점 조건을 읽는다.
public enum RecentCommand {
    public struct Parsed: Equatable {
        public let limit: Int
        public let period: Period?
    }

    /// 개수를 생략했을 때(commands 3절).
    private static let defaultLimit = 10
    /// 서버가 한 쪽에 주는 최대 건수(api/openapi.yaml `Limit`).
    private static let maxLimit = 50

    /// [parsePeriod]는 시점 낱말을 구간으로 읽고, 시점이 아니면 nil을 준다.
    public static func parse(_ argument: String, parsePeriod: (String) -> Period?) -> Parsed {
        let tokens = argument.split(whereSeparator: \.isWhitespace).map(String.init)
        var limit = defaultLimit
        var period: Period?
        for token in tokens {
            if let count = Int(token), count >= 1 {
                limit = min(count, maxLimit)
            } else if period == nil, let parsed = parsePeriod(token) {
                period = parsed
            }
        }
        return Parsed(limit: limit, period: period)
    }
}
