import AccountDomain
import AccountTesting
import FeatureSettingsInterface
import FeatureSettingsTesting
import PresentationCommonTesting
import RIBs
import Testing
import TimeTesting

@testable import FeatureSettings

/// 설정 RIB을 바로 답하는 UseCase 대역으로 붙여 Interactor 규칙만 본다.
@MainActor
final class SettingsInteractorTests: SettingsDependency {
    private let account = FetchSettingsAccountUseCaseStub(outcome: .failed)
    private let connections = FetchSettingsConnectionsUseCaseStub(outcome: .success([]))
    private let views = FakeSettingsViewFactory()
    private let listener = FakeSettingsListener()
    private let parent = TestParentRouter()
    private var router: (any ViewableRouting)?

    var fetchSettingsAccountUseCase: any FetchSettingsAccountUseCase { account }
    var fetchSettingsConnectionsUseCase: any FetchSettingsConnectionsUseCase { connections }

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
        account.outcome = .sessionExpired

        // when
        await attachAndOpen()

        // then
        #expect(listener.expiredCount == 1)
        #expect(connections.received.isEmpty)
    }

    @Test func 연결이실패했을때_열면_받은계정만그리는지() async {
        // given
        account.outcome = .success(SettingsAccount(authProvider: .google, itemCount: 3))
        connections.outcome = .failed

        // when
        await attachAndOpen()

        // then
        #expect(state == SettingsState(account: SettingsAccount(authProvider: .google, itemCount: 3), connections: [], status: .error))
    }

    @Test func 계정과연결을모두받았을때_열면_상태가idle인지() async {
        // given: U16-A-13
        account.outcome = .success(SettingsAccount(authProvider: .google, itemCount: 3))
        connections.outcome = .success([])

        // when
        await attachAndOpen()

        // then
        #expect(state == SettingsState(account: SettingsAccount(authProvider: .google, itemCount: 3), connections: [], status: .idle))
    }

    @Test func 설정을연뒤_휴지통에서되살렸다고알리면_부모에알리고계정을다시받는지() async {
        // given: U12-B-06
        account.outcome = .success(SettingsAccount(authProvider: .google, itemCount: 3))
        connections.outcome = .success([])
        await attachAndOpen()
        account.outcome = .success(SettingsAccount(authProvider: .google, itemCount: 4))

        // when
        views.views.last?.onAction?(.itemsRestored)
        await runCurrent()

        // then
        #expect(listener.restoredCount == 1)
        #expect(state?.account == SettingsAccount(authProvider: .google, itemCount: 4))
    }
}
