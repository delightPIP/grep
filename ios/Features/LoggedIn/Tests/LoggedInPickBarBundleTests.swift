import FeatureLoggedInAdapter
import Testing

/// 보관함 선택 바 `묶음 _`(웹 `SelectionBar`와 같음, ARC-003). 묶음 이름은 사용자가 터미널 입력줄에서 친다.
@MainActor
struct LoggedInPickBarBundleTests {
    @Test func 입력줄찍기가이어져있을때_묶음을누르면_터미널탭으로옮겨입력줄에묶음을찍는지() {
        // given
        var staged: [String] = []
        let model = LoggedInTabsModel(initialTab: .archive, onSignOut: {}, onStageCommand: { staged.append($0) })

        // when
        model.stageBundleForPicked()

        // then
        #expect(staged == ["묶음 "])
        #expect(model.selectedTab == .terminal)
    }

    @Test func 입력줄찍기가이어지지않았을때_묶음을누르면_탭을옮기지않는지() {
        // given
        let model = LoggedInTabsModel(initialTab: .archive, onSignOut: {})

        // when
        model.stageBundleForPicked()

        // then
        #expect(model.selectedTab == .archive)
        #expect(!model.canStageBundle)
    }
}
