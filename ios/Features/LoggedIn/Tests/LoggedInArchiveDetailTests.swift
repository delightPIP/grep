import FeatureLoggedInAdapter
import FeatureLoggedInUI
import GrepCore
import Testing

/// 보관함 탭에서 줄을 누르면 자세히 보기를 연다(#273, ARC-011 규칙 5·8·10·14).
@MainActor
struct LoggedInArchiveDetailTests {
    @Test func 명령을보낼수있을때_줄을누르면_보관함탭에머문채열기명령을보내고자세히보기를여는지() {
        // given
        var commands: [String] = []
        let model = LoggedInTabsModel(initialTab: .archive, onSignOut: {}, onRunCommand: { commands.append($0) })

        // when
        model.openItem(number: 7)

        // then
        #expect(commands == ["열기 7"])
        #expect(model.selectedTab == .archive)
        #expect(model.openedItemNumber == 7)
    }

    @Test func 자세히보기가열려있을때_닫기를누르면_명령없이자세히보기만닫는지() {
        // given
        var commands: [String] = []
        let model = LoggedInTabsModel(initialTab: .archive, onSignOut: {}, onRunCommand: { commands.append($0) })
        model.openItem(number: 7)

        // when
        model.closeItem()

        // then
        #expect(commands == ["열기 7"])
        #expect(model.openedItemNumber == nil)
    }

    @Test func 자세히보기가열려있을때_동작을누르면_닫고터미널탭에서그명령을실행하는지() {
        // given
        var commands: [String] = []
        let model = LoggedInTabsModel(initialTab: .archive, onSignOut: {}, onRunCommand: { commands.append($0) })
        model.openItem(number: 7)

        // when
        model.runFromItemDetail("찾기 #ai")

        // then
        #expect(commands == ["열기 7", "찾기 #ai"])
        #expect(model.openedItemNumber == nil)
        #expect(model.selectedTab == .terminal)
    }

    @Test func 명령을보낼수없을때_줄을누르면_자세히보기를열지않는지() {
        // given
        let model = LoggedInTabsModel(initialTab: .archive, onSignOut: {})

        // when
        model.openItem(number: 7)

        // then
        #expect(model.openedItemNumber == nil)
    }
}
