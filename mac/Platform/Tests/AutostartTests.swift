import Foundation
import GrepMacPlatform
import Testing

private final class FakeLoginItem: LoginItemControlling {
    var isEnabled = false
    var setCalls: [Bool] = []
    var error: Error?

    func setEnabled(_ on: Bool) throws {
        setCalls.append(on)
        if let error { throw error }
        isEnabled = on
    }
}

private struct RegisterFailed: Error {}

@MainActor
struct AutostartTests {
    private let defaults = UserDefaults(suiteName: "AutostartTests.\(UUID().uuidString)")!

    @Test func 처음실행일때_켤때시작을한번만켜는지() {
        // given
        let settings = MoleSettings(defaults: defaults)
        let loginItem = FakeLoginItem()

        // when
        let first = Autostart.enableOnce(settings: settings, loginItem: loginItem)
        let second = Autostart.enableOnce(settings: settings, loginItem: loginItem)

        // then
        #expect(first)
        #expect(!second)
        #expect(loginItem.setCalls == [true])
        #expect(settings.autostartInitialized)
    }

    @Test func 켜기가실패하면_다음실행에다시시도하는지() {
        // given
        let settings = MoleSettings(defaults: defaults)
        let loginItem = FakeLoginItem()
        loginItem.error = RegisterFailed()

        // when
        let enabled = Autostart.enableOnce(settings: settings, loginItem: loginItem)

        // then
        #expect(!enabled)
        #expect(!settings.autostartInitialized)
    }
}
