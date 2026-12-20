import FeatureSettingsInterface
import FeatureSettingsTesting
import GrepCore
import GrepCoreTesting
import RIBs
import AccountDomain
import AccountTesting
import Testing

@testable import FeatureSettings

/// 설정 RIB을 가짜 Repository로 붙여 Interactor 규칙만 본다.
@MainActor
final class SettingsInteractorTests: SettingsDependency {
    private let repository = FakeSettingsRepository()
    private let views = FakeSettingsViewFactory()
    private let listener = FakeSettingsListener()
    private let parent = TestParentRouter()
    private var router: (any ViewableRouting)?

    var settingsRepository: any SettingsRepository { repository }

    isolated deinit {
        if let router { parent.detach(router) }
    }

    private var state: SettingsState? { views.views.last?.state }

    private func attachAndOpen() async {
        let build = SettingsBuilder(dependency: self, viewFactory: views).build(listener: listener)
        parent.attach(build.router)
        router = build.router
        await runCurrent()
        views.views.last?.onAction?(.open)
        await runCurrent()
    }

    @Test func 계정이만료로답했을때_열면_연결은묻지않고만료를알리는지() async {
        // given
        repository.accountOutcome = .sessionExpired

        // when
        await attachAndOpen()

        // then
        #expect(listener.expiredCount == 1)
        #expect(repository.connectionsRequestCount == 0)
    }

    @Test func 연결이실패했을때_열면_받은계정만그리는지() async {
        // given
        repository.accountOutcome = .success(SettingsAccount(authProvider: .google, itemCount: 3))
        repository.connectionsOutcome = .failed

        // when
        await attachAndOpen()

        // then
        #expect(state == SettingsState(account: SettingsAccount(authProvider: .google, itemCount: 3), connections: [], status: .error))
    }

    @Test func 계정과연결을모두받았을때_열면_상태가idle인지() async {
        // given: U16-A-13
        repository.accountOutcome = .success(SettingsAccount(authProvider: .google, itemCount: 3))
        repository.connectionsOutcome = .success([])

        // when
        await attachAndOpen()

        // then
        #expect(state == SettingsState(account: SettingsAccount(authProvider: .google, itemCount: 3), connections: [], status: .idle))
    }
}
