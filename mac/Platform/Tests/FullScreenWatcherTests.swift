import GrepCore
import GrepCoreTesting
import GrepMacPlatform
import Testing

/// 전체 화면 앱이 앞에 있으면 두더지를 숨기라고 알리는 감시(DSK-001 규칙 3, Windows `fullscreen.rs`).
@MainActor
struct FullScreenWatcherTests {
    @MainActor
    private final class Screen {
        var isFull = false
        var changes: [Bool] = []
    }

    private let screen = Screen()
    private let sleeper = FakeSleeper()

    private func start() -> FullScreenWatcher {
        let watcher = FullScreenWatcher(
            sleeper: sleeper,
            isInFront: { [screen] in screen.isFull },
            onChange: { [screen] in screen.changes.append($0) }
        )
        watcher.start()
        return watcher
    }

    @Test func 앞앱이전체화면이되었다가끝났을때_2초마다보면_바뀔때만한번씩알리는지() async {
        // given
        let watcher = start()
        await runCurrent()

        // when
        await sleeper.advance(by: .seconds(2))
        screen.isFull = true
        await sleeper.advance(by: .seconds(2))
        await sleeper.advance(by: .seconds(2))
        screen.isFull = false
        await sleeper.advance(by: .seconds(2))

        // then
        #expect(screen.changes == [true, false])
        watcher.stop()
    }

    @Test func 이미전체화면앱이앞에있을때_감시를시작하면_기다리지않고알리는지() async {
        // given: 전체 화면 중에 앱이 켜짐
        screen.isFull = true

        // when
        let watcher = start()
        await runCurrent()

        // then
        #expect(screen.changes == [true])
        watcher.stop()
    }

    @Test func 감시를멈췄을때_전체화면이되어도_알리지않는지() async {
        // given
        let watcher = start()
        await runCurrent()
        watcher.stop()

        // when
        screen.isFull = true
        await sleeper.advance(by: .seconds(4))

        // then
        #expect(screen.changes.isEmpty)
    }
}
