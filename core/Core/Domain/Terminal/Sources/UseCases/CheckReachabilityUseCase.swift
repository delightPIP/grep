/// 서버가 답하는지만 확인한다(COM-010). 결과는 `ObserveReachabilityUseCase`로 온다.
@MainActor
public protocol CheckReachabilityUseCase {
    func execute() async
}

public struct CheckReachabilityUseCaseImpl: CheckReachabilityUseCase {
    private let reachability: any ServerReachability

    public init(reachability: any ServerReachability) {
        self.reachability = reachability
    }

    public func execute() async {
        await reachability.check()
    }
}
