import FeatureArchiveInterface
import FeatureLoggedInAdapter
import FeatureSettingsInterface
import GrepCore
import Testing

/// core 보관함·설정 RIB의 뷰와 탭 모델을 잇는 `LoggedInTabsComposer`(#203).
@MainActor
struct LoggedInTabsComposerTests {
    @Test func 모델이붙기전에core가그렸을때_모델을붙이면_마지막상태를받는지() {
        // given
        let composer = LoggedInTabsComposer()
        let archiveView = composer.makeArchiveView()
        let settingsView = composer.makeSettingsView()
        archiveView.render(ArchiveViewState(archive: ArchiveState(items: [makeItem(number: 7)])))
        settingsView.render(SettingsViewState(settings: SettingsState(account: SettingsAccount(authProvider: .google, itemCount: 1))))
        let model = LoggedInTabsModel(onSignOut: {})

        // when
        composer.attach(model)

        // then
        #expect(model.archivePresentation.items.map(\.number) == [7])
        #expect(model.settingsPresentation.accountLabel == "Google 계정")
    }

    @Test func 모델이붙어있을때_core가다시그리면_모델이바로바뀌는지() {
        // given
        let composer = LoggedInTabsComposer()
        let archiveView = composer.makeArchiveView()
        let model = LoggedInTabsModel(onSignOut: {})
        composer.attach(model)

        // when
        archiveView.render(ArchiveViewState(archive: ArchiveState(items: [makeItem(number: 3), makeItem(number: 2)])))

        // then
        #expect(model.archivePresentation.items.map(\.number) == [3, 2])
    }

    @Test func core뷰가붙어있을때_탭에서동작을보내면_core뷰의리스너가받는지() {
        // given
        let composer = LoggedInTabsComposer()
        let archiveView = composer.makeArchiveView()
        let settingsView = composer.makeSettingsView()
        let archiveListener = ArchiveListenerSpy()
        let settingsListener = SettingsListenerSpy()
        archiveView.listener = archiveListener
        settingsView.listener = settingsListener

        // when
        composer.sendArchive(.open)
        composer.sendArchive(.more)
        composer.sendSettings(.open)

        // then
        #expect(archiveListener.received == [.open, .more])
        #expect(settingsListener.received == [.open])
    }

    @Test func 전세션상태가남아있을때_다시로그인해새뷰가만들어지면_그상태를버리는지() {
        // given
        let composer = LoggedInTabsComposer()
        composer.makeArchiveView().render(ArchiveViewState(archive: ArchiveState(items: [makeItem(number: 9)])))

        // when
        _ = composer.makeArchiveView()
        let model = LoggedInTabsModel(onSignOut: {})
        composer.attach(model)

        // then
        #expect(model.archivePresentation.items.isEmpty)
    }

    private func makeItem(number: Int) -> ItemSummary {
        ItemSummary(
            number: number,
            kind: .link,
            title: "자료 \(number)",
            source: "example.com",
            status: .ready,
            tags: [],
            savedAt: "2026-11-26T05:03:00Z"
        )
    }
}

@MainActor
private final class ArchiveListenerSpy: ArchivePresentableListener {
    private(set) var received: [ArchiveViewAction] = []
    func handle(_ action: ArchiveViewAction) { received.append(action) }
}

@MainActor
private final class SettingsListenerSpy: SettingsPresentableListener {
    private(set) var received: [SettingsViewAction] = []
    func handle(_ action: SettingsViewAction) { received.append(action) }
}
