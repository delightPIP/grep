import CommonDomain

/// 자료 한 건 보기·고치기(ARC-011, ARC-002·004).
@MainActor
public protocol ItemRepository: AnyObject {
    func detail(number: Int, accessToken: String) async -> ItemDetailOutcome
    /// 비운 칸(`nil`)은 바꾸지 않는다.
    func revise(
        number: Int, title: String?, summary: String?, removeTags: [String]?, accessToken: String
    ) async -> ItemReviseOutcome
}

/// 자세히 보기 결과.
public enum ItemDetailOutcome: Equatable {
    case detail(ItemDetail)
    case notFound(numbers: [Int])
    case sessionExpired
    case failed(CommandFailure)
    case cancelled
}

/// 고치기 결과.
public enum ItemReviseOutcome: Equatable {
    case revised(ItemSummary)
    case notFound
    case sessionExpired
    case failed(CommandFailure)
    case cancelled
}
