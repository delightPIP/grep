import ItemDomain

import protocol RIBsChannel.ShellCallError
import protocol RIBsChannel.ShellProvided

/// 공유로 넘겼지만 끝내 저장하지 못한 것들(MOB-003 규칙 6). 공유 시트가 닫힌 뒤 실패해도 알림을 잃지 않게
/// 플랫폼이 쌓아 두고, 터미널이 열릴 때 한 번 가져가 첫 줄에 알린다. 공유 시트가 없는 플랫폼은 늘 비어 있다.
@MainActor
public protocol ShareFailureInbox: AnyObject, ShellProvided {
    /// 쌓인 실패를 꺼낸다. 꺼낸 것은 다시 나오지 않는다.
    func take() async throws(ShareFailureInboxError) -> [ShareFailureNotice]
}

/// 쌓인 실패를 꺼내지 못했다. 코어는 알림 없이 계속한다.
public enum ShareFailureInboxError: ShellCallError, Equatable, Sendable {
    case cancelled
    /// 저장소를 읽을 수 없다(셸 오류 포함).
    case unavailable

    public static func transport(_ message: String) -> ShareFailureInboxError { .unavailable }
}

/// 공유 시트가 없는 플랫폼(웹 등)의 빈 받은 편지함.
@MainActor
public final class EmptyShareFailureInbox: ShareFailureInbox {
    public init() {}

    public func take() -> [ShareFailureNotice] { [] }
}
