import ItemDomain

/// 미리 쌓아 둔 공유 실패를 한 번만 주는 `ShareFailureSource`.
@MainActor
public final class FakeShareFailureSource: ShareFailureSource {
    private var notices: [ShareFailureNotice]

    public init(notices: [ShareFailureNotice] = []) {
        self.notices = notices
    }

    public func take() async -> [ShareFailureNotice] {
        defer { notices = [] }
        return notices
    }
}
