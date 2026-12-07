import GrepDomain
import ItemDomain

/// `TrashRepository` 대역. 정해 둔 결과를 돌려주고 받은 호출을 남긴다.
@MainActor
public final class FakeTrashRepository: TrashRepository {
    public var moveOutcome: TrashMoveOutcome
    public var pageOutcome: TrashPageOutcome
    public var emptyOutcome: TrashEmptyOutcome
    public private(set) var trashedNumbers: [[Int]] = []
    public private(set) var restoredNumbers: [[Int]] = []

    public init(
        moveOutcome: TrashMoveOutcome = .moved([]),
        pageOutcome: TrashPageOutcome = .page(total: 0, items: [], nextCursor: nil),
        emptyOutcome: TrashEmptyOutcome = .emptied(count: 0)
    ) {
        self.moveOutcome = moveOutcome
        self.pageOutcome = pageOutcome
        self.emptyOutcome = emptyOutcome
    }

    public func trash(numbers: [Int], accessToken: String) async -> TrashMoveOutcome {
        trashedNumbers.append(numbers)
        return moveOutcome
    }

    public func restore(numbers: [Int], accessToken: String) async -> TrashMoveOutcome {
        restoredNumbers.append(numbers)
        return moveOutcome
    }

    public func list(limit: Int, cursor: String?, accessToken: String) async -> TrashPageOutcome { pageOutcome }

    public func empty(accessToken: String) async -> TrashEmptyOutcome { emptyOutcome }
}
