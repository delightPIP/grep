/// 이 기기에 남기는 터미널 기록(COM-009).
public struct TerminalHistoryRecord: Equatable, Sendable {
    /// 기록을 남긴 계정(`SignedInSession.subject`). 다른 계정이면 되살리지 않는다.
    public let subject: String
    /// 화면이 만든 기록 본문(JSON).
    public let payload: String

    public init(subject: String, payload: String) {
        self.subject = subject
        self.payload = payload
    }
}
