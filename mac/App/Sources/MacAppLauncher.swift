import Foundation
import GrepAppRoot
import GrepCore
import GrepPlatform
import RIBsSwiftUI

/// 빠른 창의 core 앱 트리를 만든다. iOS `AppLauncher`와 같은 포트 구현을 쓰고, 공유 확장 대기열은 맥에 없다.
@MainActor
final class MacAppLauncher {
    let host = SwiftUIViewHost<RootScreen>()
    let authService: any AuthService
    let httpTransport: any HTTPTransport
    private let app: GrepApp<MacAppViewFactory>
    private var isStarted = false

    init(onStatus: @escaping @MainActor (_ itemCount: Int, _ selectionCount: Int) -> Void) {
        let authService = Self.resolveAuthService()
        let httpTransport = URLSessionHTTPTransport(baseURL: Self.resolveBaseURL())
        let platform = PlatformServices(
            authService: authService,
            httpTransport: httpTransport,
            clipboard: PasteboardClipboardPort(),
            files: URLSessionFilePort(),
            historyStore: UserDefaultsHistoryStore()
        )
        self.authService = authService
        self.httpTransport = httpTransport
        self.app = GrepApp(
            viewFactory: MacAppViewFactory(authService: authService, httpTransport: httpTransport, onStatus: onStatus),
            platform: platform
        )
    }

    func start() {
        guard !isStarted else { return }
        isStarted = true
        app.start(host: host)
    }

    private static func resolveBaseURL() -> URL {
        let candidates = [
            UserDefaults.standard.string(forKey: "grepBaseURL"),
            Bundle.main.object(forInfoDictionaryKey: "GREP_API_BASE_URL") as? String,
        ]
        for raw in candidates.compactMap({ $0 }) {
            if let url = URL(string: raw), ["http", "https"].contains(url.scheme?.lowercased()) { return url }
        }
        return URL(string: "http://localhost:8080")!
    }

    private static func resolveAuthService() -> any AuthService {
        let urlString = UserDefaults.standard.string(forKey: "supabaseURL")
            ?? (Bundle.main.object(forInfoDictionaryKey: "SUPABASE_URL") as? String)
        let key = UserDefaults.standard.string(forKey: "supabasePublishableKey")
            ?? (Bundle.main.object(forInfoDictionaryKey: "SUPABASE_PUBLISHABLE_KEY") as? String)
        if let urlString, let url = URL(string: urlString), let key, !key.isEmpty {
            return WebAuthService(configuration: .init(supabaseURL: url, publishableKey: key))
        }
        return UnconfiguredAuthService()
    }
}
