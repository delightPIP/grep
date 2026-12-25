import AccountDomain
import AccountTesting
import AuthDomain
import AuthTesting
import CommonDomain
import ConnectionDomain
import ConnectionTesting
import FeatureArchiveTesting
import FeatureLoggedInInterface
import FeatureLoggedInTesting
import FeatureSettingsTesting
import FeatureTerminalTesting
import PresentationCommonTesting
import RIBs
import TimeTesting

@testable import FeatureLoggedIn

/// LoggedIn 컨테이너를 UseCase 대역과 자식 화면 대역으로 붙여 두는 받침. 세션의 계정은 `user-a`다.
@MainActor
final class LoggedInFixture: LoggedInDependency {
    let session = FetchSessionUseCaseStub()
    let itemCount = FetchItemCountUseCaseStub()
    let notices = TakeConnectionNoticesUseCaseStub()
    let signOut = SignOutUseCaseStub()
    let signOutEverywhere = SignOutEverywhereUseCaseStub()
    let terminal = TerminalBuildableSpy()
    let archive = ArchiveBuildableSpy()
    let settings = SettingsBuildableSpy()
    let listener = FakeLoggedInListener()
    private let parent = TestParentRouter()
    private var router: (any ViewableRouting)?

    var fetchSessionUseCase: any FetchSessionUseCase { session }
    var fetchItemCountUseCase: any FetchItemCountUseCase { itemCount }
    var takeConnectionNoticesUseCase: any TakeConnectionNoticesUseCase { notices }
    var signOutUseCase: any SignOutUseCase { signOut }
    var signOutEverywhereUseCase: any SignOutEverywhereUseCase { signOutEverywhere }

    isolated deinit {
        detach()
    }

    func attach(pendingInput: PendingInput? = nil) async {
        let builder = LoggedInBuilder(
            dependency: self, terminalBuilder: terminal, archiveBuilder: archive, settingsBuilder: settings
        )
        let router = builder.build(listener: listener, pendingInput: pendingInput)
        parent.attach(router)
        self.router = router
        await runCurrent()
    }

    /// 자료 수까지 받은 화면.
    func attachLoaded() async {
        await attach()
        await respondItemCount(.success(34))
    }

    func detach() {
        guard let router else { return }
        parent.detach(router)
        self.router = nil
    }

    func respondItemCount(_ outcome: FetchOutcome<Int>) async {
        itemCount.respond(outcome)
        await runCurrent()
    }

    func requestSignOut() async {
        terminal.listener?.didRequestSignOut()
        await runCurrent()
    }

    func requestSignOutEverywhere() async {
        terminal.listener?.didRequestSignOutEverywhere()
        await runCurrent()
    }

    func respondSignOutEverywhere(_ outcome: SignOutEverywhereOutcome) async {
        signOutEverywhere.respond(outcome)
        await runCurrent()
    }
}
