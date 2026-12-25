import AccountDomain
import AuthDomain
import CommonDomain
import ConnectionDomain
import FeatureArchiveInterface
import FeatureLoggedInInterface
import FeatureSettingsInterface
import FeatureTerminalInterface
import PresentationCommon
import RIBs

/// 로그인한 동안의 컨테이너(ADR-0015 결정 1). 계정에 딸린 일만 한다: `GET /me`, 만료 전에 치던 줄 되살리기, 만료, 로그아웃.
/// 화면에 그리는 것은 자식 `Terminal`·`Archive`·`Settings`가 한다. 컨테이너는 자식 사이 알림을 잇는다.
final class LoggedInInteractor: Interactor, TerminalListener, ArchiveListener, SettingsListener {

    private let fetchSession: any FetchSessionUseCase
    private let fetchItemCount: any FetchItemCountUseCase
    private let takeConnectionNotices: any TakeConnectionNoticesUseCase
    private let signOut: any SignOutUseCase
    private let signOutEverywhere: any SignOutEverywhereUseCase
    private weak var listener: (any LoggedInListener)?
    /// 자식 터미널. Router가 쥐고 있어 약하게 든다.
    weak var terminal: (any TerminalHandle)?
    /// 자식 보관함·설정. 붙이지 않은 조립이면 nil.
    weak var archive: (any ArchiveHandle)?
    weak var settings: (any SettingsHandle)?
    private var isSigningOut = false
    /// 만료 전에 치던 줄. 세션의 계정이 같을 때만 되살리고, 세션을 받으면 비운다.
    private var pendingInput: PendingInput?
    /// 지금 로그인한 계정. 세션을 받기 전이거나 계정을 읽지 못하면 nil.
    private var subject: String?

    init(
        fetchSession: any FetchSessionUseCase,
        fetchItemCount: any FetchItemCountUseCase,
        takeConnectionNotices: any TakeConnectionNoticesUseCase,
        signOut: any SignOutUseCase,
        signOutEverywhere: any SignOutEverywhereUseCase,
        listener: any LoggedInListener,
        pendingInput: PendingInput?
    ) {
        self.fetchSession = fetchSession
        self.fetchItemCount = fetchItemCount
        self.takeConnectionNotices = takeConnectionNotices
        self.signOut = signOut
        self.signOutEverywhere = signOutEverywhere
        self.listener = listener
        self.pendingInput = pendingInput
        super.init()
    }

    /// `/me`가 서버에 닿았는지는 터미널이 직접 지켜본다(COM-010 규칙 3).
    override func didBecomeActive() {
        loadMe()
    }

    // MARK: TerminalListener

    func didRequestSignOut() {
        guard !isSigningOut else { return }
        isSigningOut = true
        startTask { [weak self] in
            guard let self else { return }
            await signOut.execute()
            guard !Task.isCancelled else { return }
            listener?.didSignOut()
        }
    }

    func didRequestSignOutEverywhere() {
        guard !isSigningOut else { return }
        isSigningOut = true
        startTask { [weak self] in
            guard let self else { return }
            let outcome = await signOutEverywhere.execute()
            guard !Task.isCancelled else { return }
            switch outcome {
            case .success:
                listener?.didSignOutEverywhere()
            case .failed(let reason):
                // 이 기기의 세션은 남아 있어 다시 칠 수 있게 한다(ACC-002 규칙 4).
                failSignOutEverywhere(reason)
            case .sessionExpired:
                isSigningOut = false
                expire(input: "")
            case .cancelled:
                isSigningOut = false
            }
        }
    }

    private func failSignOutEverywhere(_ reason: CommandFailure) {
        isSigningOut = false
        terminal?.showSignOutEverywhereFailed(reason)
    }

    func didExpire(input: String) {
        expire(input: input)
    }

    func didChangeItems() {
        archive?.refreshIfOpened()
    }

    func didFailPick(command: String) {
        archive?.showPickError(command)
    }

    func didSucceedPick() {
        archive?.clearPickError()
    }

    func didChangeConnections() {
        settings?.refreshConnectionsIfOpened()
    }

    // MARK: ArchiveListener, SettingsListener

    func archiveDidExpire() {
        expire(input: terminal?.input ?? "")
    }

    func settingsDidExpire() {
        expire(input: terminal?.input ?? "")
    }

    /// 터미널을 거치지 않고 되살린 자료가 있다. 터미널 `자료 N`을 다시 받는다(U12-B-06).
    func settingsDidRestoreItems() {
        startTask { [weak self] in
            await self?.refreshItemCount()
        }
    }

    private func loadMe() {
        startTask { [weak self] in
            guard let self else { return }
            let session = await fetchSession.execute()
            // 비활성화로 취소됐으면 뷰가 이미 떨어졌다. 늦게 온 답을 그리지 않는다.
            guard !Task.isCancelled else { return }
            guard let session else {
                expire(input: terminal?.input ?? "")
                return
            }
            restorePendingInput(for: session)
            guard await refreshItemCount() else { return }
            await announceConnectionNotices()
        }
    }

    /// 자료 수를 받아 터미널에 넘긴다. 넘겼으면 true.
    @discardableResult
    private func refreshItemCount() async -> Bool {
        let outcome = await fetchItemCount.execute()
        guard !Task.isCancelled else { return false }
        switch outcome {
        case .success(let itemCount):
            terminal?.showItemCount(itemCount)
            return true
        case .sessionExpired:
            expire(input: terminal?.input ?? "")
            return false
        case .failed, .cancelled:
            return false
        }
    }

    /// 모르는 사이 끊긴 AI 도구 연결을 그렙을 열 때 한 번 알린다(ACC-002 규칙 11).
    private func announceConnectionNotices() async {
        let notices = await takeConnectionNotices.execute()
        guard !Task.isCancelled else { return }
        terminal?.showConnectionNotices(notices)
    }

    /// 같은 계정으로 다시 로그인했으면 만료 전에 치던 줄을 되살린다(ACC-001 규칙 7, COM-009 규칙 4).
    /// 다른 계정이면 버린다(COM-009 규칙 3). 사용자가 그새 친 글이 있으면 터미널이 덮어쓰지 않는다.
    private func restorePendingInput(for session: SignedInSession) {
        subject = session.subject
        defer { pendingInput = nil }
        guard let pendingInput, let subject, pendingInput.subject == subject else { return }
        terminal?.restoreInput(pendingInput.text)
    }

    /// 치던 줄을 들려 부모에게 보낸다. 부모가 로그인 화면으로 바꾼다(ACC-001 규칙 7).
    /// 계정을 모르면(세션을 못 받음) 받아 둔 되살릴 줄을 그대로 돌려준다.
    /// 로그아웃 중이면 알리지 않는다. 사용자가 끝낸 세션을 만료로 보이지 않게 한다.
    private func expire(input: String) {
        guard !isSigningOut else { return }
        guard let subject else {
            listener?.didExpire(pendingInput: pendingInput)
            return
        }
        listener?.didExpire(pendingInput: input.isEmpty ? nil : PendingInput(text: input, subject: subject))
    }
}
