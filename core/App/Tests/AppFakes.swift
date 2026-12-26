import FeatureArchiveInterface
import FeatureArchiveTesting
import FeatureLoggedOutInterface
import FeatureLoggedOutTesting
import FeatureSettingsInterface
import FeatureSettingsTesting
import FeatureTerminalInterface
import FeatureTerminalTesting
import GrepAppRoot
import RIBs

@MainActor
final class FakeRootView: RootViewControllable {
    var screen: (any ViewControllable)?
    func showScreen(_ screen: any ViewControllable) { self.screen = screen }
    func hideScreen(_ screen: any ViewControllable) { if self.screen === screen { self.screen = nil } }
}

/// 피처별 가짜 팩토리를 묶어 앱 전체 팩토리로 쓴다.
@MainActor
final class FakeAppViewFactory: GrepAppViewFactory {
    let root = FakeRootView()
    let loggedOut = FakeLoggedOutViewFactory()
    let loggedIn = FakeTerminalViewFactory()
    let archive = FakeArchiveViewFactory()
    let settings = FakeSettingsViewFactory()

    func makeRootView() -> FakeRootView { root }
    func makeLoggedOutView() -> any LoggedOutViewContract { loggedOut.makeLoggedOutView() }
    func makeTerminalView() -> any TerminalViewContract { loggedIn.makeTerminalView() }
    func makeArchiveView() -> any ArchiveViewContract { archive.makeArchiveView() }
    func makeSettingsView() -> any SettingsViewContract { settings.makeSettingsView() }
}

@MainActor
final class FakeHost: ViewHost {
    var shown: FakeRootView?
    func show(_ view: FakeRootView) { shown = view }
    func hide(_ view: FakeRootView) { shown = nil }
}
