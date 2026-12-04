import FeatureArchiveInterface
import FeatureSettingsInterface
import RIBs

/// core 보관함·설정 RIB의 뷰를 만들고, 그 상태를 탭 모델(`LoggedInTabsModel`)에 넘긴다(#203, ADR-0017).
/// 웹 `LoggedInComposer`와 같은 자리다. RIB 뷰는 로그인할 때 만들어지고 탭 모델은 터미널 화면을 그릴 때 만들어지므로,
/// 모델이 붙기 전에 온 상태는 들고 있다가 `attach`에서 넘긴다.
@MainActor
public final class LoggedInTabsComposer {
    private var archive: ArchiveState?
    private var settings: SettingsState?
    /// 지금 붙은 탭 뷰. 각 RIB의 Router가 쥐고 있어 약하게 든다.
    private weak var archiveView: TabArchiveView?
    private weak var settingsView: TabSettingsView?
    private weak var model: LoggedInTabsModel?

    public init() {}

    /// 새 보관함 뷰(로그인할 때마다). 전 세션의 보관함 상태를 버린다.
    public func makeArchiveView() -> any ArchiveViewContract {
        archive = nil
        let view = TabArchiveView(composer: self)
        archiveView = view
        return view
    }

    /// 새 설정 뷰(로그인할 때마다). 전 세션의 설정 상태를 버린다.
    public func makeSettingsView() -> any SettingsViewContract {
        settings = nil
        let view = TabSettingsView(composer: self)
        settingsView = view
        return view
    }

    /// 탭 모델을 붙이고 지금까지 받은 상태를 넘긴다.
    public func attach(_ model: LoggedInTabsModel) {
        self.model = model
        model.showArchive(archive)
        model.showSettings(settings)
    }

    public func sendArchive(_ action: ArchiveViewAction) {
        archiveView?.listener?.handle(action)
    }

    public func sendSettings(_ action: SettingsViewAction) {
        settingsView?.listener?.handle(action)
    }

    fileprivate func showArchive(_ state: ArchiveState?) {
        archive = state
        model?.showArchive(state)
    }

    fileprivate func showSettings(_ state: SettingsState?) {
        settings = state
        model?.showSettings(state)
    }
}

/// 보관함 RIB의 뷰. 자기 화면을 갖지 않고 상태를 `LoggedInTabsComposer`에 넘긴다.
@MainActor
private final class TabArchiveView: ArchiveViewContract {
    weak var listener: (any ArchivePresentableListener)?
    private weak var composer: LoggedInTabsComposer?

    init(composer: LoggedInTabsComposer) {
        self.composer = composer
    }

    func render(_ state: ArchiveViewState) { composer?.showArchive(state.archive) }
}

/// 설정 RIB의 뷰. 자기 화면을 갖지 않고 상태를 `LoggedInTabsComposer`에 넘긴다.
@MainActor
private final class TabSettingsView: SettingsViewContract {
    weak var listener: (any SettingsPresentableListener)?
    private weak var composer: LoggedInTabsComposer?

    init(composer: LoggedInTabsComposer) {
        self.composer = composer
    }

    func render(_ state: SettingsViewState) { composer?.showSettings(state.settings) }
}
