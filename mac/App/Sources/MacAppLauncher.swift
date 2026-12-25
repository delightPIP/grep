import AuthInfrastructure
import FeatureLoggedInAdapter
import Foundation
import GrepAppRoot
import GrepPlatform
import ItemDomain
import RIBsSwiftUI

/// 빠른 창의 core 앱 트리를 만든다. iOS `AppLauncher`와 같은 포트 구현을 쓰고, 공유 확장 대기열은 맥에 없다.
@MainActor
final class MacAppLauncher {
    let host = SwiftUIViewHost<RootScreen>()
    /// 두더지에 놓은 것을 저장한다(DSK-002).
    let saveDroppedItems: any SaveItemsUseCase
    /// 두더지 카드가 빠른 창 터미널에 명령을 넘기는 통로(DSK-002 `되살리기`).
    let commandSink: QuickCommandSink
    private let app: GrepApp<MacAppViewFactory>
    private var isStarted = false

    init(onStatus: @escaping @MainActor (_ itemCount: Int, _ selectionCount: Int) -> Void) {
        let platform = PlatformServices(
            authService: Self.resolveAuthService(),
            httpTransport: URLSessionHTTPTransport(baseURL: Self.resolveBaseURL()),
            clipboard: PasteboardClipboardPort(),
            files: URLSessionFilePort(),
            historyStore: UserDefaultsHistoryStore()
        )
        saveDroppedItems = platform.makeSaveItemsUseCase()
        let commandSink = QuickCommandSink()
        self.commandSink = commandSink
        self.app = GrepApp(
            viewFactory: MacAppViewFactory(
                trashClient: HTTPTrashClient(
                    fetchTrash: platform.makeFetchTrashUseCase(),
                    restoreItems: platform.makeRestoreItemsUseCase(),
                    emptyTrash: platform.makeEmptyTrashUseCase()
                ),
                commandSink: commandSink, onStatus: onStatus
            ),
            platform: platform
        )
    }

    func start() {
        guard !isStarted else { return }
        isStarted = true
        app.start(host: host)
    }

    /// 개발 빌드에서만 `defaults write`로 서버·로그인 주소를 바꿔 볼 수 있다. 배포 빌드는 Info.plist 값만 쓴다.
    private static func debugOverride(_ key: String) -> String? {
        #if DEBUG
        return UserDefaults.standard.string(forKey: key)
        #else
        return nil
        #endif
    }

    private static func resolveBaseURL() -> URL {
        let candidates = [
            debugOverride("grepBaseURL"),
            Bundle.main.object(forInfoDictionaryKey: "GREP_API_BASE_URL") as? String,
        ]
        for raw in candidates.compactMap({ $0 }) {
            if let url = URL(string: raw), ["http", "https"].contains(url.scheme?.lowercased()) { return url }
        }
        return URL(string: "http://localhost:8080")!
    }

    private static func resolveAuthService() -> any AuthService {
        let urlString = debugOverride("supabaseURL")
            ?? (Bundle.main.object(forInfoDictionaryKey: "SUPABASE_URL") as? String)
        let key = debugOverride("supabasePublishableKey")
            ?? (Bundle.main.object(forInfoDictionaryKey: "SUPABASE_PUBLISHABLE_KEY") as? String)
        if let urlString, let url = URL(string: urlString), let key, !key.isEmpty {
            return WebAuthService(configuration: .init(supabaseURL: url, publishableKey: key))
        }
        return UnconfiguredAuthService()
    }
}
