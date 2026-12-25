import CommonDomain

/// 휴지통(ARC-008). 버리기·되살리기·목록·비우기.
@MainActor
public protocol TrashRepository: AnyObject {
    func trash(numbers: [Int], accessToken: String) async -> TrashMoveOutcome
    func restore(numbers: [Int], accessToken: String) async -> TrashMoveOutcome
    func list(limit: Int, cursor: String?, accessToken: String) async -> TrashPageOutcome
    func empty(accessToken: String) async -> TrashEmptyOutcome
}

/// 버리기·되살리기 결과.
public enum TrashMoveOutcome: Equatable {
    case moved([ItemRef])
    /// 없는 번호가 있어 하나도 옮기지 않았다.
    case notFound(numbers: [Int])
    case sessionExpired
    case failed(CommandFailure)
    case cancelled
}

/// 휴지통 목록 한 쪽.
public enum TrashPageOutcome: Equatable {
    case page(total: Int, items: [TrashEntry], nextCursor: String?)
    case sessionExpired
    case failed(CommandFailure)
    case cancelled
}

/// 휴지통 비우기 결과.
public enum TrashEmptyOutcome: Equatable {
    case emptied(count: Int)
    case sessionExpired
    case failed(CommandFailure)
    case cancelled
}
