import CommonDomain

/// 넘길 글 받기와 복사 측정 이벤트(COM-008, ARC-003, #105).
@MainActor
public protocol HandoffRepository: AnyObject {
    /// [numbers]의 순서대로 넘길 글을 받는다.
    func compose(numbers: [Int], accessToken: String) async -> HandoffOutcome
    /// 묶음 자료를 번호 큰 순으로 넘긴다.
    func compose(bundle: String, accessToken: String) async -> HandoffOutcome
    /// 복사한 뒤 `handoff_copied`를 보고한다. 결과는 없고, 실패해도 서버 도달 신호를 바꾸지 않는다.
    func reportCopied(numbers: [Int], method: HandoffMethod, accessToken: String) async
}

/// 넘길 글 결과.
public enum HandoffOutcome: Equatable {
    case composed(HandoffResult)
    /// 번호 중 하나라도 없거나 휴지통에 있다. 서버는 아무것도 만들지 않았다(ARC-001 규칙 10).
    case notFound(numbers: [Int])
    /// `넘기기 <묶음>`의 묶음이 없다.
    case bundleNotFound
    case sessionExpired
    case failed(CommandFailure)
    case cancelled
}

/// 넘긴 방법. 고른 자료(`pick`), 이어 쓰기(`pipe`), 묶음 넘기기(`bundle`).
public enum HandoffMethod: Equatable, Sendable {
    case pick
    case pipe
    case bundle
}
