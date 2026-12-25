import CommonTesting
import HandoffDomain

// 넘기기 UseCase 대역. 화면 테스트와 Example이 쓴다.

public final class ComposeHandoffUseCaseStub: UseCaseStub<[Int], HandoffOutcome>, ComposeHandoffUseCase {
    public init(outcome: HandoffOutcome? = nil) {
        super.init(outcome: outcome, cancelled: .cancelled)
    }

    public func execute(numbers: [Int]) async -> HandoffOutcome {
        await answer(numbers)
    }
}

public final class ComposeBundleHandoffUseCaseStub: UseCaseStub<String, HandoffOutcome>, ComposeBundleHandoffUseCase {
    public init(outcome: HandoffOutcome? = nil) {
        super.init(outcome: outcome, cancelled: .cancelled)
    }

    public func execute(bundle: String) async -> HandoffOutcome {
        await answer(bundle)
    }
}

public final class CopyHandoffTextUseCaseStub: UseCaseStub<String, Bool>, CopyHandoffTextUseCase {
    public init(outcome: Bool? = true) {
        super.init(outcome: outcome, cancelled: false)
    }

    public func execute(_ text: String) async -> Bool {
        await answer(text)
    }
}

/// `ReportHandoffCopiedUseCase`가 받은 값.
public struct ReportHandoffCopiedCall: Equatable, Sendable {
    public let numbers: [Int]
    public let method: HandoffMethod

    public init(numbers: [Int], method: HandoffMethod) {
        self.numbers = numbers
        self.method = method
    }
}

public final class ReportHandoffCopiedUseCaseStub: UseCaseStub<ReportHandoffCopiedCall, Void>, ReportHandoffCopiedUseCase {
    public init(outcome: Void? = ()) {
        super.init(outcome: outcome, cancelled: ())
    }

    public func execute(numbers: [Int], method: HandoffMethod) async {
        await answer(ReportHandoffCopiedCall(numbers: numbers, method: method))
    }
}
