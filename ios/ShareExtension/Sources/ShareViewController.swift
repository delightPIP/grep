import AuthDomain
import FeatureShareUI
import GrepAppRoot
import GrepPlatform
import SwiftUI
import UIKit

/// 공유 확장 진입점(#216). 받은 것을 #204 대기열에 넣고 바로 올려 본 뒤 결과를 보인다.
@MainActor
final class ShareViewController: UIViewController {
    private var host: UIHostingController<ShareSheetView>?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        show(.saving)
        Task { await run() }
    }

    private func run() async {
        guard let queue = FileShareQueue.appGroup() else {
            show(.unreadable)
            return
        }
        let read = await ShareInputReader.read(
            extensionContext?.inputItems as? [NSExtensionItem] ?? [],
            staging: queue.stagingDirectory
        )
        // MOB-003 규칙 2: 만료됐으면 갱신 토큰으로 새로 받는다. 갱신에 실패하면 로그인 안 됨으로 본다.
        let token = await Self.accessToken()
        // 확장은 실행마다 새 세션 이름을 쓴다. 끝난 전송의 이벤트는 앱이 이 이름으로 받는다(U13-A-07).
        let transfer = BackgroundShareTransfer(
            baseURL: Self.baseURL,
            identifier: SharedContainer.makeExtensionSessionID(),
            bodyDirectory: queue.directory.appendingPathComponent("Bodies", isDirectory: true)
        )
        let saver = CoreShareSaver(
            saveRepository: ShareSaveAssembly.makeSaveRepository(httpTransport: transfer),
            accessToken: { token },
            fileDirectory: queue.directory,
            uploader: transfer
        )
        let flow = ShareExtensionFlow(
            queue: queue,
            hasSession: { token != nil },
            ownerSubject: token.flatMap { AccessTokenSubject.read(from: $0) },
            saver: saver,
            detail: saver.detail(for:),
            failureLog: FileShareFailureLog(directory: queue.directory)
        )
        show(ShareSheetState(await flow.run(read.inputs), read: read), hasUnreadable: read.hasUnreadable)
    }

    private func show(_ state: ShareSheetState, hasUnreadable: Bool = false) {
        let sheet = ShareSheetView(state: state, hasUnreadable: hasUnreadable) { [weak self] in self?.close() }
        if let host {
            host.rootView = sheet
            return
        }
        let controller = UIHostingController(rootView: sheet)
        controller.view.backgroundColor = .clear
        addChild(controller)
        controller.view.frame = view.bounds
        controller.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(controller.view)
        controller.didMove(toParent: self)
        host = controller
    }

    private func close() {
        extensionContext?.completeRequest(returningItems: nil)
    }

    /// 앱과 같은 Supabase 설정이 있으면 갱신까지 하고, 없으면(비밀값 없이 빌드) 저장된 토큰이 살아 있을 때만 쓴다.
    private static func accessToken() async -> String? {
        let store = KeychainSessionStore()
        if let configuration = WebAuthService.Configuration(infoDictionary: Bundle.main.infoDictionary ?? [:]) {
            return try? await WebAuthService(configuration: configuration, sessionStore: store).accessToken()
        }
        return store.load().flatMap { $0.expiresAt > Date() ? $0.accessToken : nil }
    }

    /// 앱과 같은 서버 주소(Info.plist `GREP_API_BASE_URL`, 없으면 로컬).
    private static var baseURL: URL {
        if let raw = Bundle.main.object(forInfoDictionaryKey: "GREP_API_BASE_URL") as? String,
           let url = URL(string: raw),
           ["http", "https"].contains(url.scheme?.lowercased())
        {
            return url
        }
        return URL(string: "http://localhost:8080")!
    }
}
