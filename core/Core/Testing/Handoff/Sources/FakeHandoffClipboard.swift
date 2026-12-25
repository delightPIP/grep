import HandoffDomain

/// 복사 결과를 테스트가 정하는 `HandoffClipboard`.
@MainActor
public final class FakeHandoffClipboard: HandoffClipboard {
    public private(set) var copied: [String] = []
    /// false면 넣지 못한다.
    public var isAllowed = true

    public init() {}

    public func copy(_ text: String) async -> Bool {
        copied.append(text)
        return isAllowed
    }
}
