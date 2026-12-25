import AuthInfrastructure
import BackgroundTasks
import Foundation
import GrepAppRoot
import GrepPlatform
import UIKit

/// 앱 안에서 공유 대기열을 비우는 곳 하나(#204, ADR-IOS-009 결정 3).
/// - 앱이 앞으로 나올 때, 끝난 백그라운드 전송의 이벤트를 받을 때(U13-A-07),
///   예약한 백그라운드 작업이 돌 때(U13-A-06) 같은 대기열을 비운다.
/// - 앱 세션 이름을 쓰는 전송은 여기 하나만 만든다. 한 프로세스에 같은 이름의 세션이 둘이면 안 된다.
@MainActor
final class ShareUploadService {
    static let shared = ShareUploadService()

    /// 연결이 돌아오기를 기다릴 최소 간격. 시스템이 실제 시각을 정한다.
    private static let refreshDelay: TimeInterval = 15 * 60

    private var drainer: ShareQueueDrainer?
    private var transfer: BackgroundShareTransfer?
    private var baseURL: URL?
    private var isDraining = false
    /// 다른 세션 이름(공유 확장)의 이벤트를 받으려고 만든 전송. 이벤트가 끝나면 놓는다.
    private var eventReceivers: [String: BackgroundShareTransfer] = [:]

    private init() {}

    /// 앱 실행 때(`AppLauncher`) 한 번 붙인다. 로그인은 앱과 같은 인스턴스를 받아 토큰 갱신이 겹치지 않게 한다.
    /// 이미 붙였으면 그대로 둔다. 앱 그룹 권한이 없으면 할 일이 없다.
    func configure(baseURL: URL, authService: any AuthService) {
        guard drainer == nil, let queue = FileShareQueue.appGroup() else { return }
        let transfer = BackgroundShareTransfer(baseURL: baseURL, bodyDirectory: Self.bodyDirectory(queue))
        transfer.onEventsFinished = { [weak self] in self?.finishEvents(for: SharedContainer.backgroundSessionID) }
        let saver = CoreShareSaver(
            saveRepository: ShareSaveAssembly.makeSaveRepository(httpTransport: transfer),
            accessToken: { try? await authService.accessToken() },
            fileDirectory: queue.directory,
            uploader: transfer
        )
        self.transfer = transfer
        self.baseURL = baseURL
        self.drainer = ShareQueueDrainer(queue: queue, saver: saver, failureLog: FileShareFailureLog(directory: queue.directory))
    }

    /// 대기열을 한 번 비운다. 이미 비우는 중이면 넘어간다. 끝나면 `completion(남은 칸 있음)`.
    func drain(completion: (@MainActor (Bool) -> Void)? = nil) {
        guard let drainer, !isDraining else {
            completion?(hasPending)
            return
        }
        isDraining = true
        // 백그라운드에서 깨어났을 때도 비우기를 마칠 시간을 받는다.
        let backgroundTask = UIApplication.shared.beginBackgroundTask(withName: "share-drain")
        Task {
            let result = await drainer.drain()
            isDraining = false
            completion?(result.remainingCount > 0)
            if backgroundTask != .invalid { UIApplication.shared.endBackgroundTask(backgroundTask) }
        }
    }

    // MARK: 끝난 백그라운드 전송 이벤트(U13-A-07)

    private var completionHandlers: [String: () -> Void] = [:]

    /// 앱 대리자가 받은 이벤트. 그 세션을 다시 만들어 이벤트를 받고, 다 받으면 완료 처리기를 부른 뒤 대기열을 비운다.
    func handleEvents(for identifier: String, completionHandler: @escaping () -> Void) {
        completionHandlers[identifier] = completionHandler
        guard identifier != SharedContainer.backgroundSessionID else {
            // 앱 세션은 `configure`에서 만든 전송이 이미 받는다.
            return
        }
        guard eventReceivers[identifier] == nil, let baseURL, let queue = FileShareQueue.appGroup() else {
            completionHandlers.removeValue(forKey: identifier)?()
            return
        }
        let receiver = BackgroundShareTransfer(
            baseURL: baseURL,
            identifier: identifier,
            bodyDirectory: Self.bodyDirectory(queue)
        )
        receiver.onEventsFinished = { [weak self] in self?.finishEvents(for: identifier) }
        eventReceivers[identifier] = receiver
    }

    private func finishEvents(for identifier: String) {
        eventReceivers[identifier] = nil
        let handler = completionHandlers.removeValue(forKey: identifier)
        // 확장이 끝나 이어 가지 못한 다음 단계(올린 뒤 저장)는 대기열을 다시 비워 잇는다(U13-A-06).
        drain { _ in handler?() }
    }

    // MARK: 백그라운드 비우기 작업(U13-A-06)

    /// 앱 실행 직후(`didFinishLaunching`) 등록한다.
    func registerRefreshTask() {
        // 처리기를 주 큐에서 받는다. `MainActor.assumeIsolated`가 이 전제를 쓴다.
        BGTaskScheduler.shared.register(forTaskWithIdentifier: SharedContainer.drainTaskID, using: .main) { task in
            guard let refresh = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            MainActor.assumeIsolated { self.runRefresh(refresh) }
        }
    }

    /// 앱이 뒤로 갈 때 대기열이 남았으면 예약한다.
    func scheduleRefreshIfNeeded() {
        guard hasPending else { return }
        let request = BGAppRefreshTaskRequest(identifier: SharedContainer.drainTaskID)
        request.earliestBeginDate = Date(timeIntervalSinceNow: Self.refreshDelay)
        do {
            try BGTaskScheduler.shared.submit(request)
        } catch {
            // 시뮬레이터나 백그라운드 새로 고침을 끈 기기에서는 예약할 수 없다. 앱을 열 때 비운다.
        }
    }

    private func runRefresh(_ task: BGAppRefreshTask) {
        task.expirationHandler = { task.setTaskCompleted(success: false) }
        drain { [weak self] hasRemaining in
            if hasRemaining { self?.scheduleRefreshIfNeeded() }
            task.setTaskCompleted(success: !hasRemaining)
        }
    }

    private var hasPending: Bool {
        !(FileShareQueue.appGroup()?.pending().isEmpty ?? true)
    }

    private static func bodyDirectory(_ queue: FileShareQueue) -> URL {
        queue.directory.appendingPathComponent("Bodies", isDirectory: true)
    }
}

/// 백그라운드 전송 이벤트와 백그라운드 작업을 받는 앱 대리자.
/// 앱 실행기를 여기서 만들어, 화면 없이 백그라운드로 깨어날 때도 대기열 비우기가 붙어 있게 한다.
@MainActor
final class GrepAppDelegate: NSObject, UIApplicationDelegate {
    let launcher = AppLauncher()

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        // 백그라운드 작업 처리기는 실행이 끝나기 전에 등록해야 한다.
        ShareUploadService.shared.registerRefreshTask()
        return true
    }

    func application(
        _ application: UIApplication,
        handleEventsForBackgroundURLSession identifier: String,
        completionHandler: @escaping () -> Void
    ) {
        guard SharedContainer.isShareSession(identifier) else {
            completionHandler()
            return
        }
        ShareUploadService.shared.handleEvents(for: identifier, completionHandler: completionHandler)
    }
}
