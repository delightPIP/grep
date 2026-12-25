import AccountDomain
import AuthDomain
import AuthInfrastructure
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

    private let authService: any AuthService
    private let accountRepository: any AccountRepository
    private let connectionRepository: any ConnectionRepository
    private weak var listener: (any LoggedInListener)?
    /// 자식 터미널. Router가 쥐고 있어 약하게 든다.
    weak var terminal: (any TerminalHandle)?
    /// 자식 보관함·설정. 붙이지 않은 조립이면 nil.
    weak var archive: (any ArchiveHandle)?
    weak var settings: (any SettingsHandle)?
    private var isSigningOut = false
    /// 만료 전에 치던 줄. 접근 토큰의 계정이 같을 때만 되살리고, 토큰을 받으면 비운다.
    private var pendingInput: PendingInput?
    /// 지금 로그인한 계정(접근 토큰의 `sub`). 토큰을 받기 전이거나 읽지 못하면 nil.
    private var subject: String?

    init(
        authService: any AuthService,
        accountRepository: any AccountRepository,
        connectionRepository: any ConnectionRepository,
        listener: any LoggedInListener,
        pendingInput: PendingInput?
    ) {
        self.authService = authService
        self.accountRepository = accountRepository
        self.connectionRepository = connectionRepository
        self.listener = listener
        self.pendingInput = pendingInput
        super.init()
    }

    /// `/me`가 서버에 닿았는지는 조립이 Repository에 넘긴 전송으로 터미널이 직접 받는다(COM-010 규칙 3).
    override func didBecomeActive() {
        loadMe()
    }

    // MARK: TerminalListener

    func didRequestSignOut() {
        guard !isSigningOut else { return }
        isSigningOut = true
        startTask { [weak self] in
            guard let self else { return }
            try? await authService.signOut()
            guard !Task.isCancelled else { return }
            listener?.didSignOut()
        }
    }

    func didRequestSignOutEverywhere() {
        guard !isSigningOut else { return }
        isSigningOut = true
        startTask { [weak self] in
            guard let self else { return }
            // AI 도구 연결과 갱신 토큰을 차례로 끊는다. 하나라도 끊지 못하면 멈추고 실패로 알린다.
            // 이 기기의 세션은 그대로 두어 다시 칠 수 있게 한다(ACC-002 규칙 4).
            let token: String?
            do {
                token = try await authService.accessToken()
            } catch {
                failSignOutEverywhere(.disconnected)
                return
            }
            guard !Task.isCancelled else { return }
            guard let token else {
                isSigningOut = false
                expire(input: "")
                return
            }
            switch await connectionRepository.revokeAll(accessToken: token) {
            case .success, .notFound:
                break
            case .failed(let reason):
                failSignOutEverywhere(reason)
                return
            case .sessionExpired:
                isSigningOut = false
                expire(input: "")
                return
            case .cancelled:
                isSigningOut = false
                return
            }
            guard !Task.isCancelled else { return }
            do {
                try await authService.signOutEverywhere()
            } catch {
                // 인증 계층은 닿지 못한 것만 알려 준다(`AuthServiceError`).
                failSignOutEverywhere(.disconnected)
                return
            }
            guard !Task.isCancelled else { return }
            listener?.didSignOutEverywhere()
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
            guard let self else { return }
            let token = try? await authService.accessToken()
            guard !Task.isCancelled, let token else { return }
            let outcome = await accountRepository.loadItemCount(accessToken: token)
            guard !Task.isCancelled else { return }
            switch outcome {
            case .success(let itemCount): terminal?.showItemCount(itemCount)
            case .sessionExpired: expire(input: terminal?.input ?? "")
            case .failed, .cancelled: break
            }
        }
    }

    /// 모르는 사이 끊긴 AI 도구 연결을 그렙을 열 때 한 번 알린다(ACC-002 규칙 11).
    private func announceConnectionNotices(accessToken: String) async {
        let notices = await connectionRepository.takeNotices(accessToken: accessToken)
        guard !Task.isCancelled else { return }
        terminal?.showConnectionNotices(notices)
    }

    private func loadMe() {
        startTask { [weak self] in
            guard let self else { return }
            let token = try? await authService.accessToken()
            // 비활성화로 취소됐으면 뷰가 이미 떨어졌다. 늦게 온 답을 그리지 않는다.
            guard !Task.isCancelled else { return }
            guard let token else {
                expire(input: terminal?.input ?? "")
                return
            }
            restorePendingInput(for: token)
            let outcome = await accountRepository.loadItemCount(accessToken: token)
            guard !Task.isCancelled else { return }
            switch outcome {
            case .success(let itemCount):
                terminal?.showItemCount(itemCount)
                await announceConnectionNotices(accessToken: token)
            case .sessionExpired: expire(input: terminal?.input ?? "")
            case .failed, .cancelled: break
            }
        }
    }

    /// 같은 계정으로 다시 로그인했으면 만료 전에 치던 줄을 되살린다(ACC-001 규칙 7, COM-009 규칙 4).
    /// 다른 계정이면 버린다(COM-009 규칙 3). 사용자가 그새 친 글이 있으면 터미널이 덮어쓰지 않는다.
    private func restorePendingInput(for token: String) {
        subject = AccessTokenSubject.read(from: token)
        defer { pendingInput = nil }
        guard let pendingInput, let subject, pendingInput.subject == subject else { return }
        terminal?.restoreInput(pendingInput.text)
    }

    /// 치던 줄을 들려 부모에게 보낸다. 부모가 로그인 화면으로 바꾼다(ACC-001 규칙 7).
    /// 계정을 모르면(토큰을 못 받음) 받아 둔 되살릴 줄을 그대로 돌려준다.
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
