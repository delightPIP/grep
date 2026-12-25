import NetworkInfrastructure
import TerminalDomain

/// 앱의 전송(`ObservedTransport`)이 알리는 도달 신호를 터미널에 잇는다(COM-010 규칙 3).
@MainActor
public final class ServerReachabilityImpl: ServerReachability {
    private let source: any ReachabilitySource

    public init(source: any ReachabilitySource) {
        self.source = source
    }

    public func observe(_ onObserved: (@MainActor (_ isReachable: Bool) -> Void)?) {
        source.onReachabilityObserved = onObserved
    }

    public func check() async {
        await source.checkReachability()
    }
}
