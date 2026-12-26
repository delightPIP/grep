import CommonTesting
import ItemDomain

// 휴지통 UseCase 대역. 화면 테스트와 Example이 쓴다.

public final class TrashItemsUseCaseStub: UseCaseStub<[Int], TrashMoveOutcome>, TrashItemsUseCase {
    public init(outcome: TrashMoveOutcome? = nil) {
        super.init(outcome: outcome, cancelled: .cancelled)
    }

    public func execute(numbers: [Int]) async -> TrashMoveOutcome {
        await answer(numbers)
    }
}

public final class RestoreItemsUseCaseStub: UseCaseStub<[Int], TrashMoveOutcome>, RestoreItemsUseCase {
    public init(outcome: TrashMoveOutcome? = nil) {
        super.init(outcome: outcome, cancelled: .cancelled)
    }

    public func execute(numbers: [Int]) async -> TrashMoveOutcome {
        await answer(numbers)
    }
}

/// `FetchTrashUseCase`가 받은 값.
public struct FetchTrashCall: Equatable, Sendable {
    public let limit: Int
    public let cursor: String?

    public init(limit: Int, cursor: String?) {
        self.limit = limit
        self.cursor = cursor
    }
}

public final class FetchTrashUseCaseStub: UseCaseStub<FetchTrashCall, TrashPageOutcome>, FetchTrashUseCase {
    public init(outcome: TrashPageOutcome? = nil) {
        super.init(outcome: outcome, cancelled: .cancelled)
    }

    public func execute(limit: Int, cursor: String?) async -> TrashPageOutcome {
        await answer(FetchTrashCall(limit: limit, cursor: cursor))
    }
}

public final class EmptyTrashUseCaseStub: UseCaseStub<Void, TrashEmptyOutcome>, EmptyTrashUseCase {
    public init(outcome: TrashEmptyOutcome? = nil) {
        super.init(outcome: outcome, cancelled: .cancelled)
    }

    public func execute() async -> TrashEmptyOutcome {
        await answer(())
    }
}
