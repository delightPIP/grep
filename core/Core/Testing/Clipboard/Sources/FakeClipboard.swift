import ClipboardInfrastructure

/// 복사 결과를 테스트가 정하는 클립보드.
@MainActor
public final class FakeClipboard: ClipboardPort {
    public private(set) var copied: [String] = []
    /// 있으면 이 오류로 넣지 못한다.
    public var failure: ClipboardError?

    public init() {}

    public func copy(_ text: String) async throws(ClipboardError) {
        copied.append(text)
        if let failure { throw failure }
    }
}
