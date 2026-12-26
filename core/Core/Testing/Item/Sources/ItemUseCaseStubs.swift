import CommonTesting
import ItemDomain

// 자세히 보기·고치기·공유 실패 UseCase 대역. 화면 테스트와 Example이 쓴다.

public final class FetchItemDetailUseCaseStub: UseCaseStub<Int, ItemDetailOutcome>, FetchItemDetailUseCase {
    public init(outcome: ItemDetailOutcome? = nil) {
        super.init(outcome: outcome, cancelled: .cancelled)
    }

    public func execute(number: Int) async -> ItemDetailOutcome {
        await answer(number)
    }
}

/// `ReviseItemUseCase`가 받은 값.
public struct ReviseItemCall: Equatable, Sendable {
    public let number: Int
    public let title: String?
    public let summary: String?
    public let removeTags: [String]?

    public init(number: Int, title: String?, summary: String?, removeTags: [String]?) {
        self.number = number
        self.title = title
        self.summary = summary
        self.removeTags = removeTags
    }
}

public final class ReviseItemUseCaseStub: UseCaseStub<ReviseItemCall, ItemReviseOutcome>, ReviseItemUseCase {
    public init(outcome: ItemReviseOutcome? = nil) {
        super.init(outcome: outcome, cancelled: .cancelled)
    }

    public func execute(number: Int, title: String?, summary: String?, removeTags: [String]?) async -> ItemReviseOutcome {
        await answer(ReviseItemCall(number: number, title: title, summary: summary, removeTags: removeTags))
    }
}

public final class TakeShareFailuresUseCaseStub: UseCaseStub<Void, [ShareFailureNotice]>, TakeShareFailuresUseCase {
    public init(outcome: [ShareFailureNotice]? = []) {
        super.init(outcome: outcome, cancelled: [])
    }

    public func execute() async -> [ShareFailureNotice] {
        await answer(())
    }
}
