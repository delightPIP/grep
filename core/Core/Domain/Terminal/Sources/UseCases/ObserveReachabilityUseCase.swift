/// 요청이 서버에 닿았는지를 지켜본다(COM-010 규칙 3).
@MainActor
public protocol ObserveReachabilityUseCase {
    /// 요청마다 그 결과보다 먼저 [onObserved]를 부른다. 결과 줄보다 `✓ 연결됨`이 먼저 찍혀야 한다. nil이면 그만 지켜본다.
    func execute(_ onObserved: (@MainActor (_ isReachable: Bool) -> Void)?)
}

public struct ObserveReachabilityUseCaseImpl: ObserveReachabilityUseCase {
    private let reachability: any ServerReachability

    public init(reachability: any ServerReachability) {
        self.reachability = reachability
    }

    public func execute(_ onObserved: (@MainActor (_ isReachable: Bool) -> Void)?) {
        reachability.observe(onObserved)
    }
}
