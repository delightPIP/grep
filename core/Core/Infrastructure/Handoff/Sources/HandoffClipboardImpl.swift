import ClipboardInfrastructure
import HandoffDomain

/// 플랫폼 클립보드(`ClipboardPort`)에 넘길 글을 넣는다.
@MainActor
public final class HandoffClipboardImpl: HandoffClipboard {
    private let clipboard: any ClipboardPort

    public init(clipboard: any ClipboardPort) {
        self.clipboard = clipboard
    }

    public func copy(_ text: String) async -> Bool {
        do {
            try await clipboard.copy(text)
            return true
        } catch {
            return false
        }
    }
}
