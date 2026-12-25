import FeatureDesktop
import FeatureMacMole
import Foundation
import GrepMacPlatform
import Testing

/// 두더지가 숨었는지에 따라 빠른 창에 내주는 자리가 달라지는지 본다(DSK-003 규칙 2·6).
@MainActor
struct MolePanelTests {
    private func makePanel() -> MolePanel {
        MolePanel(
            controller: MoleController(handler: SilentHandler()),
            settings: MoleSettings(defaults: UserDefaults(suiteName: "MolePanelTests")!),
            onMolePressed: {},
            saveDropped: { _ in nil }
        )
    }

    @Test func 숨기지않았을때_두더지자리를보면_자리를주는지() {
        // given / when
        let panel = makePanel()

        // then
        #expect(panel.visibleMoleFrame != nil)
    }

    @Test(arguments: MoleHideReason.allCases)
    func 한시간숨기기나전체화면으로숨겼을때_두더지자리를보면_없는지(reason: MoleHideReason) {
        // given: DSK-001 규칙 3·7
        let panel = makePanel()

        // when
        panel.setHidden(true, reason: reason)

        // then
        #expect(panel.visibleMoleFrame == nil)
    }

    @Test func 전체화면중에한시간숨기기를풀었을때_두더지자리를보면_여전히없는지() {
        // given: DSK-001 규칙 13. 다시 실행해도 전체 화면이면 숨은 채다
        let panel = makePanel()
        panel.setHidden(true, reason: .fullScreen)
        panel.setHidden(true, reason: .hour)

        // when
        panel.setHidden(false, reason: .hour)

        // then
        #expect(panel.visibleMoleFrame == nil)
    }
}

private final class SilentHandler: MoleEffectHandler {
    func saveText(_ text: String) async -> MoleDropResult? { nil }
    func openQuick() {}
    func revive(_ numbers: [Int]) {}
}
