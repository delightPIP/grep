import CoreGraphics
import Foundation
import GrepMacPlatform
import Testing

@MainActor
struct MoleSettingsTests {
    private let defaults = UserDefaults(suiteName: "MoleSettingsTests.\(UUID().uuidString)")!

    @Test func 설정이없을때_읽으면_복사한링크알림은꺼져있는지() {
        // given
        let settings = MoleSettings(defaults: defaults)

        // when / then
        #expect(!settings.clipboardLinks)
        #expect(!settings.autostartInitialized)
        #expect(settings.molePosition == nil)
    }

    @Test func 자리를저장했을때_다시읽으면_같은자리인지() {
        // given
        MoleSettings(defaults: defaults).molePosition = CGPoint(x: 120, y: 48)

        // when
        let restored = MoleSettings(defaults: defaults).molePosition

        // then
        #expect(restored == CGPoint(x: 120, y: 48))
    }

    @Test func 자리값이깨져있을때_읽으면_nil인지() {
        // given
        defaults.set(["x": "왼쪽"], forKey: "molePosition")

        // when
        let restored = MoleSettings(defaults: defaults).molePosition

        // then
        #expect(restored == nil)
    }

    @Test func 알림을켰을때_다시읽으면_켜져있는지() {
        // given
        let settings = MoleSettings(defaults: defaults)

        // when
        settings.clipboardLinks = true
        settings.autostartInitialized = true

        // then
        #expect(MoleSettings(defaults: defaults).clipboardLinks)
        #expect(MoleSettings(defaults: defaults).autostartInitialized)
    }
}
