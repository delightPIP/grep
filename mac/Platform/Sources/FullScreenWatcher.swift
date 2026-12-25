import AppKit
import TimeInfrastructure

/// 전체 화면 앱(발표·게임·영상)이 앞에 있는지 2초마다 보고, 바뀔 때만 알린다(DSK-001 규칙 3, Windows `fullscreen.rs`).
@MainActor
public final class FullScreenWatcher {
    /// Windows `fullscreen.rs` `POLL`과 같다(ADR-0021 결정 4).
    public static let interval: Duration = .seconds(2)

    private let sleeper: any Sleeper
    private let isInFront: @MainActor () -> Bool
    private let onChange: @MainActor (Bool) -> Void
    private var wasInFront = false
    private var loop: Task<Void, Never>?

    public init(
        sleeper: any Sleeper = TaskSleeper(),
        isInFront: @escaping @MainActor () -> Bool = { FullScreen.isInFront() },
        onChange: @escaping @MainActor (Bool) -> Void
    ) {
        self.sleeper = sleeper
        self.isInFront = isInFront
        self.onChange = onChange
    }

    /// 바로 한 번 보고 시작한다. 전체 화면 중에 앱이 켜져도 기다리지 않고 알린다.
    public func start() {
        stop()
        check()
        loop = Task { [weak self, sleeper] in
            while !Task.isCancelled {
                await sleeper.sleep(for: Self.interval)
                guard !Task.isCancelled else { return }
                self?.check()
            }
        }
    }

    public func stop() {
        loop?.cancel()
        loop = nil
    }

    private func check() {
        let now = isInFront()
        guard now != wasInFront else { return }
        wasInFront = now
        onChange(now)
    }
}
