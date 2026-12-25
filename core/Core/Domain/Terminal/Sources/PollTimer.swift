/// 다시 묻기 전에 기다린다. `TerminalInfrastructure`가 구현한다.
@MainActor
public protocol PollTimer: AnyObject {
    /// 시간이 지나거나 작업이 취소되면 돌아온다. 취소됐는지는 부른 쪽이 확인한다.
    func wait(for duration: Duration) async
}
