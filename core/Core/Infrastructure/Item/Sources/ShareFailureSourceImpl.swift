import ItemDomain

/// 플랫폼 받은 편지함(`ShareFailureInbox`)에서 공유 실패를 꺼낸다. 꺼내지 못하면 알림 없이 계속한다.
@MainActor
public final class ShareFailureSourceImpl: ShareFailureSource {
    private let inbox: any ShareFailureInbox

    public init(inbox: any ShareFailureInbox) {
        self.inbox = inbox
    }

    public func take() async -> [ShareFailureNotice] {
        (try? await inbox.take()) ?? []
    }
}
