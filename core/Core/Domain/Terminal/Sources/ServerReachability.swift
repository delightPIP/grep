/// 요청이 서버에 닿았는지(COM-010). `TerminalInfrastructure`가 앱의 전송으로 구현한다.
@MainActor
public protocol ServerReachability: AnyObject {
    /// 요청마다 닿았는지를 [onObserved]로 알린다. 그 요청의 결과보다 먼저 온다. nil이면 그만 알린다.
    func observe(_ onObserved: (@MainActor (_ isReachable: Bool) -> Void)?)
    /// 서버가 답하는지만 묻는다. 결과는 `observe`로 온다.
    func check() async
}
