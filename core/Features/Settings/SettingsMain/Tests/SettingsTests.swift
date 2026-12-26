import AccountDomain
import AccountTesting
import CommonDomain
import ConnectionDomain
import FeatureSettingsInterface
import FeatureSettingsTesting
import PresentationCommonTesting
import RIBs
import Testing
import TimeTesting

@testable import FeatureSettings

/// 설정을 UseCase 대역으로 붙여 두는 받침. 답할 때는 테스트가 정한다.
@MainActor
private final class SettingsFixture: SettingsDependency {
    let account = FetchSettingsAccountUseCaseStub()
    let connections = FetchSettingsConnectionsUseCaseStub()
    let views = FakeSettingsViewFactory()
    let listener = FakeSettingsListener()
    private let parent = TestParentRouter()
    private var router: (any ViewableRouting)?
    private(set) var handle: (any SettingsHandle)?

    var fetchSettingsAccountUseCase: any FetchSettingsAccountUseCase { account }
    var fetchSettingsConnectionsUseCase: any FetchSettingsConnectionsUseCase { connections }

    isolated deinit {
        if let router { parent.detach(router) }
    }

    var view: FakeSettingsView { views.views.last! }
    var state: SettingsState? { view.state }

    func attach() async {
        let build = SettingsBuilder(dependency: self, viewFactory: views).build(listener: listener)
        parent.attach(build.router)
        router = build.router
        handle = build.handle
        await runCurrent()
    }

    func send(_ action: SettingsViewAction) async {
        view.onAction?(action)
        await runCurrent()
    }

    func respondAccount(_ outcome: FetchOutcome<SettingsAccount>) async {
        account.respond(outcome)
        await runCurrent()
    }

    func respondConnections(_ outcome: FetchOutcome<[ConnectionEntry]>) async {
        connections.respond(outcome)
        await runCurrent()
    }
}

/// #168 설정 탭 상태: 계정(`/me`에 있는 값만)과 AI 도구 연결(ACC-002).
@MainActor
struct SettingsTests {
    private let fixture = SettingsFixture()

    private static let me = SettingsAccount(authProvider: .github, itemCount: 34)
    private static let claude = ConnectionEntry(
        number: 1, client: "Claude", connectedAt: "2026-11-20T10:00:00+09:00", lastReadAt: nil
    )

    private func open() async {
        await fixture.send(.open)
        await fixture.respondAccount(.success(Self.me))
        await fixture.respondConnections(.success([Self.claude]))
    }

    @Test func 설정을열때_계정과연결을차례로받으면_둘다채우는지() async {
        // given
        await fixture.attach()

        // when
        await open()

        // then
        #expect(fixture.account.received.count == 1)
        #expect(fixture.connections.received.count == 1)
        #expect(fixture.state == SettingsState(account: Self.me, connections: [Self.claude]))
    }

    @Test func 설정을열때_아직받기전이면_빈설정을두는지() async {
        // given
        await fixture.attach()

        // when
        await fixture.send(.open)

        // then
        #expect(fixture.state == SettingsState(status: .loading))
        #expect(fixture.account.received.count == 1)
        #expect(fixture.connections.received.isEmpty)
    }

    @Test func 계정을받지못했을때_연결은받으면_계정없이연결만채우는지() async {
        // given
        await fixture.attach()
        await fixture.send(.open)

        // when
        await fixture.respondAccount(.failed)
        await fixture.respondConnections(.success([Self.claude]))

        // then
        #expect(fixture.state == SettingsState(account: nil, connections: [Self.claude], status: .error))
    }

    @Test func 설정을열때_세션만료로답하면_만료를알리고연결을묻지않는지() async {
        // given
        await fixture.attach()
        await fixture.send(.open)

        // when
        await fixture.respondAccount(.sessionExpired)

        // then
        #expect(fixture.listener.expiredCount == 1)
        #expect(fixture.connections.received.isEmpty)
    }

    @Test func 설정을연적이있을때_연결이바뀌었다고하면_연결만다시받는지() async {
        // given
        await fixture.attach()
        await open()

        // when
        fixture.handle?.refreshConnectionsIfOpened()
        await runCurrent()
        await fixture.respondConnections(.success([]))

        // then
        #expect(fixture.account.received.count == 1)
        #expect(fixture.connections.received.count == 2)
        #expect(fixture.state == SettingsState(account: Self.me, connections: []))
    }

    @Test func 설정을연적이없을때_연결이바뀌었다고하면_받지않는지() async {
        // given
        await fixture.attach()

        // when
        fixture.handle?.refreshConnectionsIfOpened()
        await runCurrent()

        // then
        #expect(fixture.account.received.isEmpty)
        #expect(fixture.connections.received.isEmpty)
    }
}
