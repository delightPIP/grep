import protocol RIBsChannel.ShellCallError
import protocol RIBsChannel.ShellProvided

/// 클립보드에 글을 넣는다. 플랫폼이 구현한다(웹: navigator.clipboard).
@MainActor
public protocol ClipboardPort: AnyObject, ShellProvided {
    /// 넣었으면 그대로 끝난다. 브라우저·OS가 막았으면 `.denied`(COM-008 `클립보드 거부`).
    func copy(_ text: String) async throws(ClipboardError)
}

public enum ClipboardError: ShellCallError, Equatable, Sendable {
    case cancelled
    case denied

    /// 셸이 응답을 만들지 못했다. 넣지 못한 것이므로 거부와 같게 알린다.
    public static func transport(_ message: String) -> ClipboardError { .denied }
}
