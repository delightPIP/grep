import GrepCore
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// `UIPasteboard`(맥은 `NSPasteboard`)로 구현한 클립보드 포트(COM-008).
@MainActor
public final class PasteboardClipboardPort: ClipboardPort {
    private let write: @MainActor (String) -> ClipboardResult

    public init() {
        self.write = { text in
            #if canImport(UIKit)
            UIPasteboard.general.string = text
            return .copied
            #elseif canImport(AppKit)
            NSPasteboard.general.clearContents()
            return NSPasteboard.general.setString(text, forType: .string) ? .copied : .denied
            #else
            return .denied
            #endif
        }
    }

    /// 테스트용 주입 생성자.
    public init(write: @escaping @MainActor (String) -> ClipboardResult) {
        self.write = write
    }

    public func copy(_ text: String) async -> ClipboardResult {
        write(text)
    }
}
