import AuthenticationServices
#if canImport(AppKit) && !canImport(UIKit)
import AppKit
#endif
import Foundation
#if canImport(UIKit)
import UIKit
#endif

/// 외부 OAuth 브라우저 세션을 여는 계약.
@MainActor
public protocol AuthWebSessionRunner: AnyObject {
    func authenticate(url: URL, callbackScheme: String) async throws -> URL
}

/// `ASWebAuthenticationSession` 기반 OAuth 브라우저 실행기.
@MainActor
public final class ASWebAuthSessionRunner: NSObject, AuthWebSessionRunner, ASWebAuthenticationPresentationContextProviding {
    private var activeSession: ASWebAuthenticationSession?

    public override init() {
        super.init()
    }

    public func authenticate(url: URL, callbackScheme: String) async throws -> URL {
        try await withCheckedThrowingContinuation { continuation in
            // macOS는 완료 콜백을 XPC 큐에서 부른다. 클로저가 메인 actor로 추론되면 Swift 6 격리 검사로 앱이 멈추므로
            // `@Sendable`로 떼어 두고 메인 actor로 넘어가서 처리한다.
            let session = ASWebAuthenticationSession(url: url, callbackURLScheme: callbackScheme) { @Sendable [weak self] callbackURL, error in
                Task { @MainActor in
                    self?.activeSession = nil
                    if let error {
                        continuation.resume(throwing: error)
                    } else if let callbackURL {
                        continuation.resume(returning: callbackURL)
                    } else {
                        continuation.resume(throwing: URLError(.badServerResponse))
                    }
                }
            }
            session.presentationContextProvider = self
            session.prefersEphemeralWebBrowserSession = false
            self.activeSession = session
            if !session.start() {
                self.activeSession = nil
                continuation.resume(throwing: URLError(.cannotOpenFile))
            }
        }
    }

    public func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        #if canImport(UIKit)
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        if let keyWindow = scenes.flatMap(\.windows).first(where: \.isKeyWindow) {
            return keyWindow
        }
        if let firstScene = scenes.first {
            return ASPresentationAnchor(windowScene: firstScene)
        }
        #elseif canImport(AppKit)
        // 맥 메뉴 막대 앱(ADR-0021): 로그인 시트를 빠른 창에 붙인다. 화면에 없는 새 창에 붙이면 보이지 않는다.
        if let window = NSApp.keyWindow ?? NSApp.windows.first(where: { $0.isVisible && $0.canBecomeKey }) {
            return window
        }
        #endif
        return ASPresentationAnchor()
    }
}
