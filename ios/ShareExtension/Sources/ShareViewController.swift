import FeatureShareUI
import GrepPlatform
import SwiftUI
import UIKit
import UniformTypeIdentifiers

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
        let inputs = await ShareInputReader.read(extensionContext?.inputItems as? [NSExtensionItem] ?? [])
        let session = KeychainSessionStore().load()
        let transfer = BackgroundShareTransfer(
            baseURL: Self.baseURL,
            bodyDirectory: queue.directory.appendingPathComponent("Bodies", isDirectory: true)
        )
        let saver = CoreShareSaver(
            transport: transfer,
            accessToken: { session.flatMap { $0.expiresAt > Date() ? $0.accessToken : nil } },
            fileDirectory: queue.directory,
            uploader: transfer
        )
        let flow = ShareExtensionFlow(queue: queue, hasSession: { session != nil }, saver: saver, detail: saver.detail(for:))
        show(ShareSheetState(await flow.run(inputs), inputs: inputs))
    }

    private func show(_ state: ShareSheetState) {
        let sheet = ShareSheetView(state: state) { [weak self] in self?.close() }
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
