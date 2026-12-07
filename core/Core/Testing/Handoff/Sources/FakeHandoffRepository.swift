import GrepDomain
import HandoffDomain

/// `HandoffRepository` 대역. 정해 둔 결과를 돌려주고 받은 호출을 남긴다.
@MainActor
public final class FakeHandoffRepository: HandoffRepository {
    public struct Report: Equatable {
        public let numbers: [Int]
        public let method: HandoffMethod
    }

    public var composeOutcome: HandoffOutcome
    public private(set) var composedNumbers: [[Int]] = []
    public private(set) var composedBundles: [String] = []
    public private(set) var reports: [Report] = []

    public init(composeOutcome: HandoffOutcome = .cancelled) {
        self.composeOutcome = composeOutcome
    }

    public func compose(numbers: [Int], accessToken: String) async -> HandoffOutcome {
        composedNumbers.append(numbers)
        return composeOutcome
    }

    public func compose(bundle: String, accessToken: String) async -> HandoffOutcome {
        composedBundles.append(bundle)
        return composeOutcome
    }

    public func reportCopied(numbers: [Int], method: HandoffMethod, accessToken: String) async {
        reports.append(Report(numbers: numbers, method: method))
    }
}
