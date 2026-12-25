import ClipboardInfrastructure
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// `UIPasteboard`(맥은 `NSPasteboard`)로 구현한 클립보드 포트(COM-008).
@MainActor
public final class PasteboardClipboardPort: ClipboardPort {
    /// 넣었으면 true.
    private let write: @MainActor (String) -> Bool

    public init() {
        self.write = { text in
            #if canImport(UIKit)
            UIPasteboard.general.string = text
            return true
            #elseif canImport(AppKit)
            NSPasteboard.general.clearContents()
            return NSPasteboard.general.setString(text, forType: .string)
            #else
            return false
            #endif
        }
    }

    /// 테스트용 주입 생성자.
    public init(write: @escaping @MainActor (String) -> Bool) {
        self.write = write
    }

    public func copy(_ text: String) async throws(ClipboardError) {
        guard write(text) else { throw .denied }
    }
}
