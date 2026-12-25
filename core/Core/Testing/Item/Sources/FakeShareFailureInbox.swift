import ItemDomain
import ItemInfrastructure

/// 공유 실패를 미리 쌓아 둔 받은 편지함. `take()`하면 빈다.
@MainActor
public final class FakeShareFailureInbox: ShareFailureInbox {
    private var notices: [ShareFailureNotice]

    public init(notices: [ShareFailureNotice] = []) {
        self.notices = notices
    }

    /// 아직 꺼내지 않은 알림.
    public var remaining: [ShareFailureNotice] { notices }

    public func take() -> [ShareFailureNotice] {
        defer { notices = [] }
        return notices
    }
}
