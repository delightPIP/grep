import AccountDomain
import FeatureSettingsInterface
import PresentationCommon
import RIBs

/// 설정 탭(#168). 열 때 계정과 AI 도구 연결을 차례로 받는다.
/// 하나를 받지 못하면 그 칸만 전에 받은 값을 둔다. 연결 끊기·로그아웃은 터미널에 있던 명령을 그대로 쓴다.
final class SettingsInteractor: PresentableInteractor<any SettingsViewContract>, SettingsHandle {
    private let fetchAccountUseCase: any FetchSettingsAccountUseCase
    private let fetchConnectionsUseCase: any FetchSettingsConnectionsUseCase
    private weak var listener: (any SettingsListener)?
    /// 처음 열기 전이면 nil.
    private var state: SettingsState?

    init(
        presenter: any SettingsViewContract,
        fetchAccountUseCase: any FetchSettingsAccountUseCase,
        fetchConnectionsUseCase: any FetchSettingsConnectionsUseCase,
        listener: any SettingsListener
    ) {
        self.fetchAccountUseCase = fetchAccountUseCase
        self.fetchConnectionsUseCase = fetchConnectionsUseCase
        self.listener = listener
        super.init(presenter: presenter)
    }

    override func didBecomeActive() {
        presenter.onAction = { [weak self] in self?.handle($0) }
        presenter.render(SettingsViewState(settings: state))
    }

    override func willResignActive() {
        presenter.onAction = nil
    }

    // MARK: 뷰 액션

    func handle(_ action: SettingsViewAction) {
        switch action {
        case .open: open()
        case .itemsRestored:
            listener?.settingsDidRestoreItems()
            // 설정 계정 칸의 `자료 N`도 바뀌었다. 연 적이 있으면 다시 받는다.
            if state != nil { open() }
        }
    }

    // MARK: SettingsHandle

    func refreshConnectionsIfOpened() {
        guard state != nil else { return }
        startTask { [weak self] in await self?.fetchConnections() }
    }

    // MARK: 받기

    private func open() {
        let current = state ?? SettingsState()
        update(SettingsState(account: current.account, connections: current.connections, status: .loading))
        startTask { [weak self] in
            guard let self else { return }
            var hadFailure = false
            let outcome = await fetchAccountUseCase.execute()
            guard !Task.isCancelled else { return }
            switch outcome {
            case .success(let account):
                guard let state else { return }
                update(SettingsState(account: account, connections: state.connections, status: .loading))
            case .sessionExpired:
                listener?.settingsDidExpire()
                return
            case .cancelled:
                return
            case .failed:
                hadFailure = true
            }
            await fetchConnections(accountFailed: hadFailure)
        }
    }

    private func fetchConnections(accountFailed: Bool = false) async {
        let outcome = await fetchConnectionsUseCase.execute()
        guard !Task.isCancelled, let state else { return }
        switch outcome {
        case .success(let connections):
            update(SettingsState(account: state.account, connections: connections, status: accountFailed ? .error : .idle))
        case .sessionExpired:
            listener?.settingsDidExpire()
        case .failed:
            update(SettingsState(account: state.account, connections: state.connections, status: .error))
        case .cancelled:
            break
        }
    }

    private func update(_ next: SettingsState) {
        guard next != state else { return }
        state = next
        presenter.render(SettingsViewState(settings: next))
    }
}
