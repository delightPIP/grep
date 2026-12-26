import FeatureTerminalInterface
import TerminalCommandKit
import TerminalDomain

/// `고르기`·`넘기기`·`찾기 … | 넘기기`(commands 3절, COM-008). 기능별 코드는 같은 이름의 확장 파일에 있다.
public final class TerminalHandoffCommands: TerminalCommandBase<TerminalHandoffUseCases>, TerminalCommand {
    /// 답을 기다리는 `찾기 … | 넘기기` 확인. 다음 입력 한 번이 답이다(COM-007 규칙 1).
    var pendingHandoff: PendingHandoff?
    /// 서버에서 확인 중인 고르기 번호(U16-A-11). 같은 번호를 다시 눌러도 중복 요청하지 않는다.
    var pickingNumbers: Set<Int> = []

    public var hasPendingAnswer: Bool { pendingHandoff != nil }

    public func answer(_ text: String) -> Bool {
        guard let pending = pendingHandoff, let choice = pending.choice(for: text) else { return false }
        pendingHandoff = nil
        confirmHandoff(pending, choice: choice, typed: text)
        return true
    }

    public func cancelPendingAnswer() {
        pendingHandoff = nil
    }
}
