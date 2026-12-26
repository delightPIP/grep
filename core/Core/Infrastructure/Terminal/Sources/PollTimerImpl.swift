import TerminalDomain
import TimeInfrastructure

/// `Sleeper`로 기다린다.
@MainActor
public final class PollTimerImpl: PollTimer {
    private let sleeper: any Sleeper

    public init(sleeper: any Sleeper) {
        self.sleeper = sleeper
    }

    public func wait(for duration: Duration) async {
        await sleeper.sleep(for: duration)
    }
}
