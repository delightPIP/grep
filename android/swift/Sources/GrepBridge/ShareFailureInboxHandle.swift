import GrepCore

// MARK: - ShareFailureInbox

/// Kotlin이 구현한다(`MainActivity`가 `:feature:share:adapter`의 `ShareFailureStore`를 잇는다).
public protocol ShareFailureInboxBridge {
    /// 쌓인 공유 실패를 꺼낸다. core 화면 계약 JSON `[{"name":…,"reason":{"kind":…}}]`. 꺼낸 것은 다시 나오지 않는다.
    func takeJson() -> String
}

/// 공유로 끝내 저장하지 못한 것을 core에 넘긴다(MOB-003 규칙 6, iOS `FileShareFailureLog`와 같은 자리).
/// core가 터미널을 열 때 한 번 꺼내 `shareFailed` 줄로 알린다.
public final class ShareFailureInboxHandle: Sendable {
    public init() {}

    public func install(bridge: any ShareFailureInboxBridge) {
        nonisolated(unsafe) let bridge = bridge
        MainActor.assumeIsolated {
            precondition(controller == nil, "ShareFailureInboxHandle.install must be called before SwiftBridge.start")
            shareFailureInbox = BridgeShareFailureInbox(bridge: bridge)
        }
    }

    public func uninstall() {
        MainActor.assumeIsolated { shareFailureInbox = nil }
    }
}

@MainActor
final class BridgeShareFailureInbox: ShareFailureInbox {
    private let bridge: any ShareFailureInboxBridge

    init(bridge: any ShareFailureInboxBridge) {
        self.bridge = bridge
    }

    func take() -> [ShareFailureNotice] {
        guard let json = ViewJSON(text: bridge.takeJson()), case .array(let items) = json else { return [] }
        return items.compactMap(ShareFailureNotice.init(viewJSON:))
    }
}
