import FeatureArchiveInterface
import FeatureLoggedInAdapter
import FeatureLoggedInUI
import FeatureSettingsInterface
import Foundation
import ItemDomain
import Testing

@MainActor
struct LoggedInTabsModelTests {
    @Test func 기본초기화일때_시작탭을확인하면_늘터미널탭인지() {
        // given / when
        let model = LoggedInTabsModel(onSignOut: {})

        // then
        #expect(model.selectedTab == .terminal)
    }

    @Test func 자료수와고른번호가바뀌었을때_onStatus가자료수와고른수로불리는지() {
        // given
        var statuses: [[Int]] = []
        let model = LoggedInTabsModel(onSignOut: {}, onStatus: { statuses.append([$0, $1]) })

        // when
        model.updateTerminalContext(itemCount: 12, pickedNumbers: [3, 5])

        // then
        #expect(statuses == [[12, 2]])
    }

    @Test func 자료수를모를때_onStatus는불리지않는지() {
        // given
        var called = false
        let model = LoggedInTabsModel(onSignOut: {}, onStatus: { _, _ in called = true })

        // when
        model.updateTerminalContext(itemCount: nil, pickedNumbers: [3])

        // then
        #expect(!called)
    }

    @Test func 보관함탭을열고더보기와거르기를누를때_core에같은동작을보내는지() {
        // given
        var sent: [ArchiveViewAction] = []
        let model = LoggedInTabsModel(onArchiveAction: { sent.append($0) }, onSignOut: {})

        // when
        model.openArchive()
        model.loadMoreArchive()
        model.selectArchiveFilter(.bundle(name: "결제"))

        // then
        #expect(sent == [.open, .more, .select(filter: .bundle(name: "결제"))])
    }

    @Test func core가보관함목록을주면_행과더보기와자료수를그리는지() {
        // given
        let model = LoggedInTabsModel(onSignOut: {})
        let state = ArchiveState(items: [makeItem(number: 3, title: "셋째"), makeItem(number: 2, title: "둘째")], hasMore: true)

        // when
        model.showArchive(state)

        // then
        #expect(model.archivePresentation.items.map(\.number) == [3, 2])
        #expect(model.archivePresentation.hasMore)
        #expect(model.archivePresentation.statusText == "자료 2+")
        #expect(!model.archivePresentation.isLoading)
        #expect(!model.archivePresentation.isFailed)
    }

    @Test func 더보기를눌렀을때만_불러오는중을더불러오기로그리는지() {
        // given
        let model = LoggedInTabsModel(onSignOut: {})
        let loaded = ArchiveState(items: [makeItem(number: 1, title: "첫째")], hasMore: true)
        let reloading = ArchiveState(items: [makeItem(number: 1, title: "첫째")], hasMore: true, status: .loading)
        model.showArchive(loaded)

        // when
        model.openArchive()
        model.showArchive(reloading)
        let reopen = model.archivePresentation
        model.showArchive(loaded)
        model.loadMoreArchive()
        model.showArchive(reloading)
        let more = model.archivePresentation

        // then
        #expect(reopen.isLoading && !reopen.isLoadingMore)
        #expect(!more.isLoading && more.isLoadingMore)
    }

    @Test func core가처음불러오는중이면_빈목록에불러오는중을그리는지() {
        // given
        let model = LoggedInTabsModel(onSignOut: {})

        // when
        model.showArchive(ArchiveState(status: .loading))

        // then
        #expect(model.archivePresentation.isLoading)
        #expect(model.archivePresentation.statusText == "자료")
    }

    @Test func 처음불러오기가실패했을때_자료수를0으로쓰지않는지() {
        // given
        let model = LoggedInTabsModel(onSignOut: {})

        // when
        model.showArchive(ArchiveState(status: .error))

        // then
        #expect(model.archivePresentation.statusText == "자료")
    }

    @Test func 당겨서새로고침할때_core가다받을때까지기다리는지() async {
        // given
        let box = ModelBox()
        let model = LoggedInTabsModel(
            onArchiveAction: { action in
                if action == .open { box.model?.showArchive(ArchiveState(status: .loading)) }
            },
            onSignOut: {}
        )
        box.model = model
        var finished = false

        // when
        let refresh = Task { @MainActor in
            await model.refreshArchive()
            finished = true
        }
        await Task.yield()
        let finishedWhileLoading = finished
        model.showArchive(ArchiveState(items: [makeItem(number: 4, title: "넷째")]))
        await refresh.value

        // then
        #expect(!finishedWhileLoading)
        #expect(finished)
    }

    @Test func core가보관함오류를주면_실패로그리고다시받으면_실패를지우는지() {
        // given
        let model = LoggedInTabsModel(onSignOut: {})

        // when
        model.showArchive(ArchiveState(status: .error))
        let failedBeforeRetry = model.archivePresentation.isFailed
        model.showArchive(ArchiveState(items: [makeItem(number: 10, title: "복구된 자료")]))

        // then
        #expect(failedBeforeRetry)
        #expect(!model.archivePresentation.isFailed)
        #expect(model.archivePresentation.items.map(\.number) == [10])
    }

    @Test func 설정탭을열면_core에open을보내고계정을받으면_계정줄을그리는지() {
        // given
        var sent: [SettingsViewAction] = []
        let model = LoggedInTabsModel(onSettingsAction: { sent.append($0) }, onSignOut: {})

        // when
        model.openSettings()
        model.showSettings(SettingsState(account: SettingsAccount(authProvider: .github, itemCount: 12)))

        // then
        #expect(sent == [.open])
        #expect(model.settingsPresentation.accountLabel == "GitHub 계정")
        #expect(model.settingsPresentation.accountDetail == "자료 12")
    }

    @Test func 설정에서로그아웃을요청했을때_중복호출하면_콜백을한번만부르는지() {
        // given
        var signOutCount = 0
        let model = LoggedInTabsModel(
            onSignOut: { signOutCount += 1 }
        )

        // when
        model.requestSignOut()
        model.requestSignOut()

        // then
        #expect(signOutCount == 1)
        #expect(model.settingsPresentation.isSigningOut)
    }

    @Test func 설정에서모든기기로그아웃을확인했을때_중복호출하면_모든기기콜백만한번부르는지() {
        // given
        var signOutCount = 0
        var everywhereCount = 0
        let model = LoggedInTabsModel(
            onSignOut: { signOutCount += 1 },
            onSignOutEverywhere: { everywhereCount += 1 }
        )

        // when
        model.requestSignOutEverywhere()
        model.requestSignOutEverywhere()
        model.requestSignOut()

        // then
        #expect(everywhereCount == 1)
        #expect(signOutCount == 0)
        #expect(model.settingsPresentation.isSigningOut)
        #expect(model.settingsPresentation.canSignOutEverywhere)
    }

    @Test func 모든기기콜백이없을때_설정을그리면_모든기기버튼을막는지() {
        // given
        let model = LoggedInTabsModel(onSignOut: {})

        // when
        let presentation = model.settingsPresentation

        // then
        #expect(!presentation.canSignOutEverywhere)
    }

    @Test func 같은탭을다시눌렀을때_reselect를호출하면_해당탭트리거만증가하는지() {
        // given
        let model = LoggedInTabsModel(onSignOut: {})

        // when
        model.reselect(tab: .terminal)
        model.reselect(tab: .archive)
        model.reselect(tab: .settings)

        // then
        #expect(model.terminalScrollToBottomTrigger == 1)
        #expect(model.archiveScrollToTopTrigger == 1)
        #expect(model.settingsResetToRootTrigger == 1)
    }

    @Test func 보관함에서자료를고른상태일때_isPickingInArchive와해제를확인하면_탭바숨김과해제가동작하는지() {
        // given
        let item = makeItem(number: 28, title: "파란컵 캡처.png")
        let model = LoggedInTabsModel(initialTab: .archive, onSignOut: {})
        model.showArchive(ArchiveState(items: [item]))

        // when
        model.updateTerminalContext(itemCount: 1, pickedNumbers: [28])
        let pickingBeforeClear = model.isPickingInArchive
        let summaryBeforeClear = model.archivePresentation.pickedSummary
        model.clearPicked()

        // then
        #expect(pickingBeforeClear)
        // ARC-003 규칙 14: 링크는 호스트 낱말과 번호.
        #expect(summaryBeforeClear == "example.com 28")
        #expect(!model.isPickingInArchive)
        #expect(model.archivePresentation.pickedCount == 0)
    }

    @Test func 종류가다른자료를골랐을때_보관함고른것줄을그리면_종류낱말과번호로쓰는지() {
        // given
        let items = [
            ItemSummary(number: 25, kind: .file, title: "겨울 음료 트렌드 보고서.pdf", source: "pdf", status: .ready, tags: [], savedAt: "2026-11-26T05:03:00Z"),
            ItemSummary(number: 12, kind: .text, title: "캠페인 카피 초안", source: nil, status: .ready, tags: [], savedAt: "2026-11-26T05:03:00Z"),
        ]
        let model = LoggedInTabsModel(initialTab: .archive, onSignOut: {})
        model.showArchive(ArchiveState(items: items))

        // when
        model.updateTerminalContext(itemCount: 2, pickedNumbers: [25, 12])

        // then
        #expect(model.archivePresentation.pickedSummary == "PDF 25 · 글 12")
    }

    @Test func 터미널과이어졌을때_보관함에서해제를누르면_터미널선택비우기만부르는지() {
        // given
        var clearCount = 0
        let model = LoggedInTabsModel(
            initialTab: .archive,
            onSignOut: {},
            onClearPicked: { clearCount += 1 }
        )
        model.updateTerminalContext(itemCount: 2, pickedNumbers: [28, 30])

        // when
        model.clearPicked()

        // then
        #expect(clearCount == 1)
        // 표시는 터미널 선택이 실제로 바뀐 뒤(updateTerminalContext) 따라 바뀐다.
        #expect(model.archivePresentation.pickedCount == 2)
    }

    @Test func 자료를이미골랐을때_보관함에서다시누르면_빼기를부르고고르기는부르지않는지() {
        // given
        var picked: [Int] = []
        var unpicked: [Int] = []
        let model = LoggedInTabsModel(
            initialTab: .archive,
            onSignOut: {},
            onPickItem: { picked.append($0) },
            onUnpickItem: { unpicked.append($0) }
        )
        model.updateTerminalContext(itemCount: 2, pickedNumbers: [28])

        // when
        model.togglePick(number: 28)
        model.togglePick(number: 30)

        // then
        #expect(unpicked == [28])
        #expect(picked == [30])
    }

    @Test func 빼기콜백이없을때_고른자료를다시누르면_고르기콜백으로넘기는지() {
        // given
        var picked: [Int] = []
        let model = LoggedInTabsModel(
            onSignOut: {},
            onPickItem: { picked.append($0) }
        )
        model.updateTerminalContext(itemCount: 1, pickedNumbers: [28])

        // when
        model.togglePick(number: 28)

        // then
        #expect(picked == [28])
    }

    private func makeItem(number: Int, title: String) -> ItemSummary {
        ItemSummary(
            number: number,
            kind: .link,
            title: title,
            source: "example.com",
            status: .ready,
            listSummary: "요약",
            tags: ["태그"],
            savedAt: "2026-11-26T05:03:00Z"
        )
    }
}

@MainActor
private final class ModelBox {
    weak var model: LoggedInTabsModel?
}
